# This script fixes the route table dependency cycle for your hub-and-spoke deployment with Azure Firewall.
# 1. Deploy your Bicep template (without route tables referencing the firewall IP)
# 2. Run this script to create and associate route tables with the firewall's private IP

# Variables (edit as needed)
RESOURCE_GROUP="HubSpoke-RG"
LOCATION="swedencentral"
HUB_VNET="hub-vnet"
SPOKE1_VNET="spoke1-vnet"
SPOKE2_VNET="spoke2-vnet"
HUB_SUBNET="HubSubnet"
SPOKE1_SUBNET="Spoke1Subnet"
SPOKE2_SUBNET="Spoke2Subnet"
FIREWALL_NAME="hub-firewall"

# Get the firewall's private IP
FIREWALL_PRIVATE_IP=$(az network firewall show -g $RESOURCE_GROUP -n $FIREWALL_NAME --query "ipConfigurations[0].privateIPAddress" -o tsv)

echo "Firewall private IP: $FIREWALL_PRIVATE_IP"

# Create route tables and add default route to firewall
az network route-table create -g $RESOURCE_GROUP -n hub-rt --location $LOCATION
az network route-table create -g $RESOURCE_GROUP -n spoke1-rt --location $LOCATION
az network route-table create -g $RESOURCE_GROUP -n spoke2-rt --location $LOCATION

az network route-table route create -g $RESOURCE_GROUP --route-table-name hub-rt --name default-to-fw --address-prefix 0.0.0.0/0 --next-hop-type VirtualAppliance --next-hop-ip-address $FIREWALL_PRIVATE_IP
az network route-table route create -g $RESOURCE_GROUP --route-table-name spoke1-rt --name default-to-fw --address-prefix 0.0.0.0/0 --next-hop-type VirtualAppliance --next-hop-ip-address $FIREWALL_PRIVATE_IP
az network route-table route create -g $RESOURCE_GROUP --route-table-name spoke2-rt --name default-to-fw --address-prefix 0.0.0.0/0 --next-hop-type VirtualAppliance --next-hop-ip-address $FIREWALL_PRIVATE_IP

# Associate route tables to subnets
az network vnet subnet update -g $RESOURCE_GROUP --vnet-name $HUB_VNET --name $HUB_SUBNET --route-table hub-rt
az network vnet subnet update -g $RESOURCE_GROUP --vnet-name $SPOKE1_VNET --name $SPOKE1_SUBNET --route-table spoke1-rt
az network vnet subnet update -g $RESOURCE_GROUP --vnet-name $SPOKE2_VNET --name $SPOKE2_SUBNET --route-table spoke2-rt

echo "Route tables created and associated. All traffic will be routed through the firewall."
