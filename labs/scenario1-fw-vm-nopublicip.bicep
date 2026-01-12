// Scenario 1: Windows VM with no public IP, all traffic via Azure Firewall, RDP allowed from specific IP
param location string = resourceGroup().location
param adminUsername string
@secure()
param adminPassword string

resource vnet 'Microsoft.Network/virtualNetworks@2023-02-01' = {
  name: 'fw-demo-vnet'
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: ['10.10.0.0/16']
    }
    subnets: [
      {
        name: 'AzureFirewallSubnet'
        properties: {
          addressPrefix: '10.10.1.0/26'
        }
      }
      {
        name: 'VmSubnet'
        properties: {
          addressPrefix: '10.10.2.0/24'
        }
      }
    ]
  }
}

resource fwPip 'Microsoft.Network/publicIPAddresses@2023-02-01' = {
  name: 'fw-demo-pip'
  location: location
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource firewall 'Microsoft.Network/azureFirewalls@2023-02-01' = {
  name: 'fw-demo'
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
    natRuleCollections: [
      {
        name: 'RDP-DNAT'
        properties: {
          priority: 100
          action: {
            type: 'Dnat'
          }
          rules: [
            {
              name: 'RDP-DNAT-Rule'
              description: 'Forward RDP from firewall public IP to VM'
              sourceAddresses: ['0.0.0.0/0']
              destinationAddresses: [fwPip.properties.ipAddress]
              destinationPorts: ['3389']
              translatedAddress: vmNic.properties.ipConfigurations[0].properties.privateIPAddress
              translatedPort: '3389'
              protocols: ['TCP']
            }
          ]
        }
      }
    ]
    networkRuleCollections: [
      {
        name: 'Allow-RDP-From-Source'
        properties: {
          priority: 100
          action: {
            type: 'Allow'
          }
          rules: [
            {
              name: 'Allow-RDP'
              description: 'Allow RDP from specific IP'
              sourceAddresses: ['0.0.0.0/0']
              destinationAddresses: ['10.10.2.4'] // VM IP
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
  name: 'vm-nsg'
  location: location
  properties: {
    securityRules: [] // No inbound rules, all traffic controlled by firewall
  }
}

resource vmNic 'Microsoft.Network/networkInterfaces@2023-02-01' = {
  name: 'vm-nic'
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
        }
      }
    ]
    networkSecurityGroup: {
      id: nsg.id
    }
  }
}

resource vm 'Microsoft.Compute/virtualMachines@2023-07-01' = {
  name: 'winvm-nopub'
  location: location
  properties: {
    hardwareProfile: {
      vmSize: 'Standard_B2ms'
    }
    osProfile: {
      computerName: 'winvm-nopub'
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
  name: 'vm-rt'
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
  name: 'fw-demo-vnet/VmSubnet'
  properties: {
    addressPrefix: '10.10.2.0/24'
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
output vmPrivateIp string = vmNic.properties.ipConfigurations[0].properties.privateIPAddress
