resource "azurerm_resource_group" "rg" {
  name     = var.resource_group_name
  location = var.location
}


# Vnet
resource "azurerm_virtual_network" "vnet_cus" {
  name                = "vnet-CUS"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  address_space       = ["10.0.0.0/16"]
}

# Subnet FRONTEND
resource "azurerm_subnet" "subnet_frontend_cus" {
  name                 = "subnet1-CUS"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet_cus.name
  address_prefixes     = ["10.0.1.0/24"]
# Vnet Integration
  delegation {
    name = "appservice-delegation"

    service_delegation {
      name = "Microsoft.Web/serverFarms"

      actions = [
        "Microsoft.Network/virtualNetworks/subnets/action"
      ]
    }
  }
}


# Subnet BACKEND
resource "azurerm_subnet" "subnet_backend1_cus" {
  name                 = "subnet2-CUS"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet_cus.name
  address_prefixes     = ["10.0.2.0/24"]
}

# =========================
# Container App / Web App / BackEnd
# =========================

resource "azurerm_container_app_environment" "cae_cus" {
  name                       = "cae-cus"
  location                   = azurerm_resource_group.rg.location
  resource_group_name        = azurerm_resource_group.rg.name
  infrastructure_subnet_id   = azurerm_subnet.subnet_backend1_cus.id
  internal_load_balancer_enabled = true
}

resource "azurerm_container_app" "backend_api" {
  name                         = "backend-api"
  container_app_environment_id = azurerm_container_app_environment.cae_cus.id
  resource_group_name          = azurerm_resource_group.rg.name
  revision_mode                = "Single"

  template {
    container {
      name   = "backend-api"
      image  = "ptiemele/backend:latest"
      cpu    = 0.5
      memory = "1Gi"
    }
  }

  ingress {
    external_enabled = false
    target_port      = 8080

    traffic_weight {
      percentage      = 100
      latest_revision = true
    }
  }
}

# =========================
# Private DNS zone
# ========================= 

resource "azurerm_private_dns_zone" "aca_dns_cus" {
  name                = azurerm_container_app_environment.cae_cus.default_domain
  resource_group_name = azurerm_resource_group.rg.name
}

# Assign the DNS zone to the Vnet 
resource "azurerm_private_dns_zone_virtual_network_link" "aca_dns_link_cus" {
  name                  = "link-aca-dns-cus"
  resource_group_name   = azurerm_resource_group.rg.name
  private_dns_zone_name = azurerm_private_dns_zone.aca_dns_cus.name
  virtual_network_id    = azurerm_virtual_network.vnet_cus.id

  registration_enabled = false
}

# Add the Container App environment Private ip address to the DNS record
resource "azurerm_private_dns_a_record" "aca_wildcard_record" {
  name                = "*"
  zone_name           = azurerm_private_dns_zone.aca_dns_cus.name
  resource_group_name = azurerm_resource_group.rg.name
  ttl                 = 300

  records = [
    azurerm_container_app_environment.cae_cus.static_ip_address
  ]
}

# =========================
# App Service Plan
# =========================

resource "azurerm_service_plan" "app_service_plan_cus" {
  name                = "asp-cus-lab"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  os_type  = "Linux"
  sku_name = "B1"
}

# =========================
# App Service / Web App / FrontEnd
# =========================

resource "azurerm_linux_web_app" "web_app_cus" {
  name                = "paulapp-cus-lab"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  service_plan_id     = azurerm_service_plan.app_service_plan_cus.id

  site_config {
    application_stack {
      docker_image_name   = "ptiemele/frontend:latest"
      docker_registry_url = "https://index.docker.io"
    }
  }

  app_settings = {
    BACKEND_URL = "https://${azurerm_container_app.backend_api.ingress[0].fqdn}"
  }
}

resource "azurerm_app_service_virtual_network_swift_connection" "frontend_vnet_integration" {
  app_service_id = azurerm_linux_web_app.web_app_cus.id
  subnet_id      = azurerm_subnet.subnet_frontend_cus.id
}

# =========================
# Front Door Configuration 
# =========================

resource "azurerm_cdn_frontdoor_profile" "fd_profile" {
  name                = "fd_profile_lab"
  resource_group_name = azurerm_resource_group.rg.name
  sku_name            = "Standard_AzureFrontDoor"
}

resource "azurerm_cdn_frontdoor_endpoint" "fd_endpoint" {
  name                     = "paulapp-lab"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.fd_profile.id
}

resource "azurerm_cdn_frontdoor_origin_group" "fd_origin_group" {
  name                     = "backend-origin-group"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.fd_profile.id

  load_balancing {}
}

resource "azurerm_cdn_frontdoor_origin" "fd_origin_cus" {
  name                          = "appservice-cus-origin"
  cdn_frontdoor_origin_group_id  = azurerm_cdn_frontdoor_origin_group.fd_origin_group.id
  enabled                       = true

  host_name          = azurerm_linux_web_app.web_app_cus.default_hostname
  origin_host_header = azurerm_linux_web_app.web_app_cus.default_hostname
  
  

  certificate_name_check_enabled = true
}


resource "azurerm_cdn_frontdoor_route" "fd_route" {
  name                          = "default-route"
  cdn_frontdoor_endpoint_id     = azurerm_cdn_frontdoor_endpoint.fd_endpoint.id
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.fd_origin_group.id
  cdn_frontdoor_origin_ids      = [ azurerm_cdn_frontdoor_origin.fd_origin_cus.id ]

  supported_protocols    = ["Http", "Https"]
  patterns_to_match      = ["/*"]
  forwarding_protocol    = "HttpsOnly"
  https_redirect_enabled = true
  link_to_default_domain = true
}

# =========================
# Front Door WAF Policy
# =========================

resource "azurerm_cdn_frontdoor_firewall_policy" "fd_waf_policy" {
  name                = "fdwafpolicylab"
  resource_group_name = azurerm_resource_group.rg.name
  sku_name            = azurerm_cdn_frontdoor_profile.fd_profile.sku_name
  enabled             = true
  mode                = "Prevention"

  managed_rule {
    type    = "Microsoft_DefaultRuleSet"
    version = "2.1"
    action  = "Block"
  }
}

# =========================
# Attach WAF Policy to Front Door Endpoint
# =========================

resource "azurerm_cdn_frontdoor_security_policy" "fd_security_policy" {
  name                     = "fd-security-policy-lab"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.fd_profile.id

  security_policies {
    firewall {
      cdn_frontdoor_firewall_policy_id = azurerm_cdn_frontdoor_firewall_policy.fd_waf_policy.id

      association {
        domain {
          cdn_frontdoor_domain_id = azurerm_cdn_frontdoor_endpoint.fd_endpoint.id
        }

        patterns_to_match = ["/*"]
      }
    }
  }
}