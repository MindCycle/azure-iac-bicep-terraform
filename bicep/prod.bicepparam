using 'main.bicep'

param appName = 'inventory'
param environment = 'prod'
param sqlAdminGroupObjectId = '00000000-0000-0000-0000-000000000000' // replace with your Entra group
param sqlAdminGroupName = 'sql-admins-prod'
param alertEmail = 'alerts@example.com'
