This lab simulates a modern secure cloud architecture similar to a production environment where:

A public frontend application is exposed to users
Backend APIs remain private inside the virtual network
Azure Front Door is used for global entry, routing, and high availability
Azure WAF protects the application against common web attacks
Azure App Service hosts the frontend application
Azure Container Apps hosts the backend API
Terraform is used to automate the entire infrastructure deployment

-----------------
Technologies Used
-----------------

Terraform
Azure Front Door
Azure WAF
Azure App Service
Azure Container Apps
Azure Virtual Network
Azure Private DNS Zone
Docker
ASP.NET Core MVC
ASP.NET Core Web API

------------
Objectives
------------

The goal of this project was to:

Understand secure frontend-to-backend communication
Implement private networking inside Azure
Simulate a real-world cloud architecture
Learn how App Service communicates privately with Container Apps
Configure Azure Front Door with backend origins
Protect the application using Azure WAF
Automate the infrastructure using Terraform

-------------------------
Infrastructure Components
-------------------------

1. Virtual Network

A Virtual Network was created with two dedicated subnets:

Subnet	Purpose
subnet1-CUS	App Service VNet Integration
subnet2-CUS	Container Apps Environment

2. Azure App Service (Frontend)

The frontend MVC application was deployed using Docker.

Features:

Publicly accessible
Connected to the VNet using Regional VNet Integration
Calls the backend API privately

Terraform resources used:

azurerm_linux_web_app
azurerm_service_plan
azurerm_app_service_virtual_network_swift_connection

3. Azure Container Apps (Backend API)

The backend API was deployed inside Azure Container Apps.

Features:

Private ingress only
Internal Container Apps Environment
Accessible only through the VNet
No public exposure

Terraform resources used:

azurerm_container_app_environment
azurerm_container_app

4. Private DNS Zone

A Private DNS Zone was configured to allow the frontend App Service to resolve the backend Container App internal FQDN.

Terraform resources used:

azurerm_private_dns_zone
azurerm_private_dns_zone_virtual_network_link
azurerm_private_dns_a_record

5. Azure Front Door

Azure Front Door was configured as the global entry point of the application.

Features:

Global routing
HTTPS redirection
Load balancing capabilities
Backend origin management
High availability support

Terraform resources used:

azurerm_cdn_frontdoor_profile
azurerm_cdn_frontdoor_endpoint
azurerm_cdn_frontdoor_origin_group
azurerm_cdn_frontdoor_origin
azurerm_cdn_frontdoor_route

6. Azure WAF

Azure Web Application Firewall (WAF) was integrated with Front Door to protect the frontend application.

Features:

Managed Rule Sets
OWASP protection
Prevention mode
Layer 7 HTTP/HTTPS protection

Terraform resources used:

azurerm_cdn_frontdoor_firewall_policy
azurerm_cdn_frontdoor_security_policy
