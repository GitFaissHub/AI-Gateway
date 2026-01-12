# PowerShell script to fix route table dependency cycle for Azure Firewall hub-and-spoke deployment
# 1. Deploy your Bicep template (without route tables referencing the firewall IP)
# 2. Run this script in PowerShell to create and associate route tables with the firewall's private IP

$ResourceGroup = "HubSpoke-RG"
$Location = "swedencentral"
$HubVnet = "hub-vnet"
$Spoke1Vnet = "spoke1-vnet"
$Spoke2Vnet = "spoke2-vnet"
$HubSubnet = "HubSubnet"
$Spoke1Subnet = "Spoke1Subnet"
$Spoke2Subnet = "Spoke2Subnet"
$FirewallName = "hub-firewall"

# Get the firewall's private IP
$firewall = az network firewall show -g $ResourceGroup -n $FirewallName | ConvertFrom-Json
$FirewallPrivateIp = $firewall.ipConfigurations[0].privateIPAddress
Write-Host "Firewall private IP: $FirewallPrivateIp"

# Create route tables
az network route-table create -g $ResourceGroup -n hub-rt --location $Location
az network route-table create -g $ResourceGroup -n spoke1-rt --location $Location
az network route-table create -g $ResourceGroup -n spoke2-rt --location $Location

# Add default route to firewall
az network route-table route create -g $ResourceGroup --route-table-name hub-rt --name default-to-fw --address-prefix 0.0.0.0/0 --next-hop-type VirtualAppliance --next-hop-ip-address $FirewallPrivateIp
az network route-table route create -g $ResourceGroup --route-table-name spoke1-rt --name default-to-fw --address-prefix 0.0.0.0/0 --next-hop-type VirtualAppliance --next-hop-ip-address $FirewallPrivateIp
az network route-table route create -g $ResourceGroup --route-table-name spoke2-rt --name default-to-fw --address-prefix 0.0.0.0/0 --next-hop-type VirtualAppliance --next-hop-ip-address $FirewallPrivateIp

# Associate route tables to subnets
az network vnet subnet update -g $ResourceGroup --vnet-name $HubVnet --name $HubSubnet --route-table hub-rt
az network vnet subnet update -g $ResourceGroup --vnet-name $Spoke1Vnet --name $Spoke1Subnet --route-table spoke1-rt
az network vnet subnet update -g $ResourceGroup --vnet-name $Spoke2Vnet --name $Spoke2Subnet --route-table spoke2-rt

Write-Host "Route tables created and associated. All traffic will be routed through the firewall."
