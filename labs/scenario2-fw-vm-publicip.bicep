// Scenario 2: Windows VM with public IP and NSG allowing RDP, but Azure Firewall blocks RDP from outside
param location string = resourceGroup().location
param adminUsername string
@secure()
param adminPassword string

resource vnet 'Microsoft.Network/virtualNetworks@2023-02-01' = {
  name: 'fw-demo2-vnet'
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: ['10.20.0.0/16']
    }
    subnets: [
      {
        name: 'AzureFirewallSubnet'
        properties: {
          addressPrefix: '10.20.1.0/26'
        }
      }
      {
        name: 'VmSubnet'
        properties: {
          addressPrefix: '10.20.2.0/24'
        }
      }
    ]
  }
}

resource fwPip 'Microsoft.Network/publicIPAddresses@2023-02-01' = {
  name: 'fw-demo2-pip'
  location: location
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource firewall 'Microsoft.Network/azureFirewalls@2023-02-01' = {
  name: 'fw-demo2'
  location: location
  properties: {
    sku: {
      name: 'AZFW_VNet'
      tier: 'Standard'
    }
    ipConfigurations: [
      {
        name: 'fwconfig'
        properties: {
          subnet: {
            id: '${vnet.id}/subnets/AzureFirewallSubnet'
          }
          publicIPAddress: {
            id: fwPip.id
          }
        }
      }
    ]
    applicationRuleCollections: []
    natRuleCollections: []
    networkRuleCollections: [
      {
        name: 'Deny-RDP-From-Internet'
        properties: {
          priority: 100
          action: {
            type: 'Deny'
          }
          rules: [
            {
              name: 'Deny-RDP'
              description: 'Deny RDP from any source'
              sourceAddresses: ['*']
              destinationAddresses: ['10.20.2.4'] // VM IP
              destinationPorts: ['3389']
              protocols: ['TCP']
            }
          ]
        }
      }
    ]
  }
  dependsOn: [vnet, fwPip]
}

resource nsg 'Microsoft.Network/networkSecurityGroups@2023-02-01' = {
  name: 'vm2-nsg'
  location: location
  properties: {
    securityRules: [
      {
        name: 'Allow-RDP'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '3389'
          sourceAddressPrefix: '0.0.0.0/0'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

resource vmPip 'Microsoft.Network/publicIPAddresses@2023-02-01' = {
  name: 'vm2-pip'
  location: location
  sku: {
    name: 'Basic'
  }
  properties: {
    publicIPAllocationMethod: 'Dynamic'
  }
}

resource vmNic 'Microsoft.Network/networkInterfaces@2023-02-01' = {
  name: 'vm2-nic'
  location: location
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          subnet: {
            id: '${vnet.id}/subnets/VmSubnet'
          }
          privateIPAllocationMethod: 'Dynamic'
          publicIPAddress: {
            id: vmPip.id
          }
        }
      }
    ]
    networkSecurityGroup: {
      id: nsg.id
    }
  }
}

resource vm 'Microsoft.Compute/virtualMachines@2023-07-01' = {
  name: 'winvm-publicip'
  location: location
  properties: {
    hardwareProfile: {
      vmSize: 'Standard_B2ms'
    }
    osProfile: {
      computerName: 'winvm-publicip'
      adminUsername: adminUsername
      adminPassword: adminPassword
    }
    storageProfile: {
      imageReference: {
        publisher: 'MicrosoftWindowsServer'
        offer: 'WindowsServer'
        sku: '2022-datacenter'
        version: 'latest'
      }
      osDisk: {
        createOption: 'FromImage'
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: vmNic.id
        }
      ]
    }
  }
}

// Route table to force all traffic through firewall
resource vmRouteTable 'Microsoft.Network/routeTables@2023-02-01' = {
  name: 'vm2-rt'
  location: location
  properties: {
    routes: [
      {
        name: 'default-to-fw'
        properties: {
          addressPrefix: '0.0.0.0/0'
          nextHopType: 'VirtualAppliance'
          nextHopIpAddress: firewall.properties.ipConfigurations[0].properties.privateIPAddress
        }
      }
    ]
  }
}

// Associate route table to VM subnet
resource vmSubnetAssoc 'Microsoft.Network/virtualNetworks/subnets@2023-02-01' existing = {
  parent: vnet
  name: 'VmSubnet'
}

resource vmSubnetUpdate 'Microsoft.Network/virtualNetworks/subnets@2023-02-01' = {
  name: 'fw-demo2-vnet/VmSubnet'
  properties: {
    addressPrefix: '10.20.2.0/24'
    routeTable: {
      id: vmRouteTable.id
    }
    networkSecurityGroup: {
      id: nsg.id
    }
  }
  dependsOn: [vmRouteTable, nsg]
}

output firewallPublicIp string = fwPip.properties.ipAddress
output vmPublicIp string = vmPip.properties.ipAddress
output vmPrivateIp string = vmNic.properties.ipConfigurations[0].properties.privateIPAddress
