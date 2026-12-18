using 'main.bicep'

param appName = 'inventory'
param environment = 'dev'
param sqlAdminGroupObjectId = '00000000-0000-0000-0000-000000000000' // replace with your Entra group
param sqlAdminGroupName = 'sql-admins-dev'
param alertEmail = 'alerts@example.com'
