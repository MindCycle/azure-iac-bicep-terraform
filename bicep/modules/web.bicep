param suffix string
param location string
param tags object
param isProd bool
param appInsightsConnectionString string
param keyVaultUri string

resource plan 'Microsoft.Web/serverfarms@2025-03-01' = {
  name: 'asp-${suffix}'
  location: location
  tags: tags
  kind: 'linux'
  sku: isProd ? { name: 'P0v3', capacity: 2 } : { name: 'B1', capacity: 1 }
  properties: {
    reserved: true // Linux
    zoneRedundant: false
  }
}

resource app 'Microsoft.Web/sites@2025-03-01' = {
  name: 'app-${suffix}'
  location: location
  tags: tags
  kind: 'app,linux'
  identity: { type: 'SystemAssigned' }
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    clientAffinityEnabled: false
    siteConfig: {
      linuxFxVersion: 'DOTNETCORE|10.0'
      alwaysOn: isProd
      http20Enabled: true
      minTlsVersion: '1.2'
      ftpsState: 'Disabled'
      healthCheckPath: '/health'
      httpLoggingEnabled: true
      logsDirectorySizeLimit: 35
      detailedErrorLoggingEnabled: true
      requestTracingEnabled: true
      // Recycle the worker if it returns 10 or more 500s in 5 minutes.
      autoHealEnabled: true
      autoHealRules: {
        triggers: {
          statusCodes: [
            { status: 500, subStatus: 0, win32Status: 0, count: 10, timeInterval: '00:05:00' }
          ]
        }
        actions: {
          actionType: 'Recycle'
          minProcessExecutionTime: '00:05:00'
        }
      }
      appSettings: [
        { name: 'APPLICATIONINSIGHTS_CONNECTION_STRING', value: appInsightsConnectionString }
        { name: 'APPLICATIONINSIGHTS_AUTHENTICATION_STRING', value: 'Authorization=AAD' }
        { name: 'KeyVault__Uri', value: keyVaultUri }
      ]
    }
  }
}

// Basic auth for FTP and Kudu deploys is off: deploy with Entra ID (OIDC) instead.
resource ftp 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2025-03-01' = {
  parent: app
  name: 'ftp'
  properties: { allow: false }
}

resource scm 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2025-03-01' = {
  parent: app
  name: 'scm'
  properties: { allow: false }
}

output id string = app.id
output principalId string = app.identity.principalId
output defaultHostName string = app.properties.defaultHostName
