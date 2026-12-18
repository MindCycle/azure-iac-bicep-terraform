param suffix string
param location string
param tags object
param isProd bool
param adminGroupObjectId string
param adminGroupName string

var poolSkus = {
  dev: { name: 'BasicPool', tier: 'Basic', capacity: 50 }
  prod: { name: 'GP_Gen5', tier: 'GeneralPurpose', family: 'Gen5', capacity: 2 }
}

resource server 'Microsoft.Sql/servers@2025-01-01' = {
  name: 'sql-${suffix}'
  location: location
  tags: tags
  properties: {
    minimalTlsVersion: '1.2'
    publicNetworkAccess: 'Enabled' // limited to Azure services by the rule below; see README
    administrators: {
      administratorType: 'ActiveDirectory'
      principalType: 'Group'
      login: adminGroupName
      sid: adminGroupObjectId
      tenantId: tenant().tenantId
      azureADOnlyAuthentication: true // no SQL logins or passwords at all
    }
  }
}

resource allowAzure 'Microsoft.Sql/servers/firewallRules@2025-01-01' = {
  parent: server
  name: 'AllowAzureServices'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
}

// One elastic pool shares capacity across databases, which is cheaper than
// sizing each database for its own peak.
resource pool 'Microsoft.Sql/servers/elasticPools@2025-01-01' = {
  parent: server
  name: 'pool-${suffix}'
  location: location
  tags: tags
  sku: poolSkus[isProd ? 'prod' : 'dev']
  properties: {
    perDatabaseSettings: { minCapacity: 0, maxCapacity: isProd ? 2 : 5 }
  }
}

resource database 'Microsoft.Sql/servers/databases@2025-01-01' = {
  parent: server
  name: 'sqldb-${suffix}'
  location: location
  tags: tags
  properties: {
    elasticPoolId: pool.id
  }
}

resource auditing 'Microsoft.Sql/servers/auditingSettings@2025-01-01' = {
  parent: server
  name: 'default'
  properties: {
    state: 'Enabled'
    isAzureMonitorTargetEnabled: true
  }
}

output fullyQualifiedDomainName string = server.properties.fullyQualifiedDomainName
output databaseName string = database.name
