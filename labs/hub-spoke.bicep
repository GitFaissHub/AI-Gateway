// Route table for Hub subnet
resource hubRouteTable 'Microsoft.Network/routeTables@2023-02-01' = {
  name: 'hub-rt'
  location: location
  properties: {
    disableBgpRoutePropagation: false
    routes: [
      {
        name: 'default-to-fw'
        properties: {
          addressPrefix: '0.0.0.0/0'
          nextHopType: 'VirtualAppliance'
          nextHopIpAddress: azureFirewall.properties.ipConfigurations[0].properties.privateIPAddress
        }
      }
    ]
  }
}

// Route table for Spoke1 subnet
resource spoke1RouteTable 'Microsoft.Network/routeTables@2023-02-01' = {
  name: 'spoke1-rt'
  location: location
  properties: {
    disableBgpRoutePropagation: false
    routes: [
      {
        name: 'default-to-fw'
        properties: {
          addressPrefix: '0.0.0.0/0'
          nextHopType: 'VirtualAppliance'
          nextHopIpAddress: azureFirewall.properties.ipConfigurations[0].properties.privateIPAddress
        }
      }
    ]
  }
}

// Route table for Spoke2 subnet
resource spoke2RouteTable 'Microsoft.Network/routeTables@2023-02-01' = {
  name: 'spoke2-rt'
  location: location
  properties: {
    disableBgpRoutePropagation: false
    routes: [
      {
        name: 'default-to-fw'
        properties: {
          addressPrefix: '0.0.0.0/0'
          nextHopType: 'VirtualAppliance'
          nextHopIpAddress: azureFirewall.properties.ipConfigurations[0].properties.privateIPAddress
        }
      }
    ]
  }
}

// Bicep template for Hub and Spoke topology
// Deploys a hub VNet, two spoke VNets, and peering between them

param location string = resourceGroup().location
param hubVnetName string = 'hub-vnet'
param spoke1VnetName string = 'spoke1-vnet'
param spoke2VnetName string = 'spoke2-vnet'

// Hub VNet
resource hubVnet 'Microsoft.Network/virtualNetworks@2023-02-01' = {
  name: hubVnetName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [ '10.0.0.0/16' ]
    }
    subnets: [
      {
        name: 'HubSubnet'
        properties: {
          addressPrefix: '10.0.0.0/24'
          routeTable: {
            id: hubRouteTable.id
          }
        }
      }
      {
        name: 'AzureFirewallSubnet'
        properties: {
          addressPrefix: '10.0.1.0/26'
        }
      }
    ]
  }
}

// Azure Firewall Public IP
resource firewallPublicIp 'Microsoft.Network/publicIPAddresses@2023-02-01' = {
  name: 'hub-fw-pip'
  location: location
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

// Azure Firewall
resource azureFirewall 'Microsoft.Network/azureFirewalls@2023-02-01' = {
  name: 'hub-firewall'
  location: location
  properties: {
    sku: {
      name: 'AZFW_VNet'
      tier: 'Standard'
    }
    ipConfigurations: [
      {
        name: 'fw-config'
        properties: {
          subnet: {
            id: '${hubVnet.id}/subnets/AzureFirewallSubnet'
          }
          publicIPAddress: {
            id: firewallPublicIp.id
          }
        }
      }
    ]
  }
  dependsOn: [hubVnet, firewallPublicIp]
}

// Output firewall IPs
output firewallPublicIpAddress string = firewallPublicIp.properties.ipAddress
output firewallPrivateIpAddress string = azureFirewall.properties.ipConfigurations[0].properties.privateIPAddress

// Spoke 1 VNet
// Spoke 1 VNet
resource spoke1Vnet 'Microsoft.Network/virtualNetworks@2023-02-01' = {
  name: spoke1VnetName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [ '10.1.0.0/16' ]
    }
    subnets: [
      {
        name: 'Spoke1Subnet'
        properties: {
          addressPrefix: '10.1.0.0/24'
          routeTable: {
            id: spoke1RouteTable.id
          }
        }
      }
    ]
  }
}

// Spoke 2 VNet
resource spoke2Vnet 'Microsoft.Network/virtualNetworks@2023-02-01' = {
  name: spoke2VnetName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [ '10.2.0.0/16' ]
    }
    subnets: [
      {
        name: 'Spoke2Subnet'
        properties: {
          addressPrefix: '10.2.0.0/24'
          routeTable: {
            id: spoke2RouteTable.id
          }
        }
      }
    ]
  }
}

// Peering: Hub <-> Spoke1
resource hubToSpoke1 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-02-01' = {
  name: '${hubVnet.name}/hub-to-spoke1'
  properties: {
    remoteVirtualNetwork: {
      id: spoke1Vnet.id
    }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
    allowGatewayTransit: false
    useRemoteGateways: false
  }
}

resource spoke1ToHub 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-02-01' = {
  name: '${spoke1Vnet.name}/spoke1-to-hub'
  properties: {
    remoteVirtualNetwork: {
      id: hubVnet.id
    }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
    allowGatewayTransit: false
    useRemoteGateways: false
  }
}

// Peering: Hub <-> Spoke2
resource hubToSpoke2 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-02-01' = {
  name: '${hubVnet.name}/hub-to-spoke2'
  properties: {
    remoteVirtualNetwork: {
      id: spoke2Vnet.id
    }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
    allowGatewayTransit: false
    useRemoteGateways: false
  }
}

resource spoke2ToHub 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-02-01' = {
  name: '${spoke2Vnet.name}/spoke2-to-hub'
  properties: {
    remoteVirtualNetwork: {
      id: hubVnet.id
    }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
    allowGatewayTransit: false
    useRemoteGateways: false
  }
}
