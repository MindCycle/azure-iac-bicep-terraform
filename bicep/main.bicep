// A small, production-shaped Azure web stack: App Service on Linux, Azure SQL in an
// elastic pool with Entra-only sign-in, Key Vault with RBAC, workspace-based
// Application Insights, an availability test and alerting.
// The Terraform in ../terraform builds the same thing; see the README for a comparison.

targetScope = 'resourceGroup'

@description('Short name used in every resource name.')
@minLength(3)
@maxLength(12)
param appName string

@allowed(['dev', 'prod'])
param environment string

param location string = resourceGroup().location

@description('Object ID of the Entra ID group that administers the SQL server.')
param sqlAdminGroupObjectId string

@description('Display name of that group.')
param sqlAdminGroupName string

@description('Where alerts are emailed.')
param alertEmail string

var isProd = environment == 'prod'
var suffix = '${appName}-${environment}'
// Key Vault names are global and at most 24 characters.
var keyVaultName = take('kv-${appName}-${environment}-${uniqueString(resourceGroup().id)}', 24)
var tags = {
  app: appName
  environment: environment
  managedBy: 'bicep'
}

module monitoring 'modules/monitoring.bicep' = {
  name: 'monitoring'
  params: {
    suffix: suffix
    location: location
    tags: tags
  }
}

module web 'modules/web.bicep' = {
  name: 'web'
  params: {
    suffix: suffix
    location: location
    tags: tags
    isProd: isProd
    appInsightsConnectionString: monitoring.outputs.appInsightsConnectionString
    keyVaultUri: keyVault.outputs.uri
  }
}

module keyVault 'modules/keyvault.bicep' = {
  name: 'keyvault'
  params: {
    name: keyVaultName
    location: location
    tags: tags
    isProd: isProd
  }
}

module secretsAccess 'modules/keyvault-access.bicep' = {
  name: 'keyvault-access'
  params: {
    keyVaultName: keyVaultName
    principalId: web.outputs.principalId
  }
}

module sql 'modules/sql.bicep' = {
  name: 'sql'
  params: {
    suffix: suffix
    location: location
    tags: tags
    isProd: isProd
    adminGroupObjectId: sqlAdminGroupObjectId
    adminGroupName: sqlAdminGroupName
  }
}

module alerts 'modules/alerts.bicep' = {
  name: 'alerts'
  params: {
    suffix: suffix
    location: location
    tags: tags
    alertEmail: alertEmail
    appInsightsId: monitoring.outputs.appInsightsId
    webAppId: web.outputs.id
    healthUrl: 'https://${web.outputs.defaultHostName}/health'
  }
}

output webAppUrl string = 'https://${web.outputs.defaultHostName}'
output keyVaultUri string = keyVault.outputs.uri
output sqlServerFqdn string = sql.outputs.fullyQualifiedDomainName
