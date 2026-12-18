<# DotNetData/Examples/Test-DifferentDBMS.ps1
#>


Clear-Host

Import-Module -Name 'DotNetData' -Force


# DynamoDB

# MariaDB

# MongoDB

# MySQL
#   Set-DatabaseCredentials -Username 'root' -Server 'connect-dev.cluster-cduc6bt8l3xi.us-east-1.rds.amazonaws.com'

$mysqlConn = New-MySqlConnection -Server 'connect-dev.cluster-cduc6bt8l3xi.us-east-1.rds.amazonaws.com' -UserName 'root' -DatabaseName 'mysql'
Write-Warning -Message $mysqlConn.GetType().FullName

# Oracle

# PostgreSQL

[Npgsql.NpgsqlConnection] $postgresqlConn = New-PostgreSqlConnection -Server 'fdp-dev-postgres-cluster.cluster-cv8q40qek1lw.us-east-1.rds.amazonaws.com' -UserName 'rob_simpson' -DatabaseName 'postgres'

# SQLite

[System.Data.SQLite.SQLiteConnection] $sqliteConn = New-SqliteConnection -DataSource "${env:USERPROFILE}\AppData\Local\Devolutions\RemoteDesktopManager\Connections.db" -ReadOnly

# SQL Server

[Data.SqlClient.SqlConnection] $sqlserverConn = New-SqlServerConnection -Server 'CharDevApps01.RPC.RandallPub.net' -IntegratedSecurity -DatabaseName 'master'


[Data.Common.DbConnection[]] $conns = @(

# DynamoDB

# MariaDB

# MongoDB

# MySQL

#   $mysqlConn

# Oracle

# PostgreSQL

   $postgresqlConn

# SQLite

   $sqliteConn

# SQL Server

   $sqlserverConn

)


[Data.DataSet] $ds = New-DataSet

# Query without parameters

[Data.Common.DbDataAdapter[]] $das = New-DataAdapter -Connection $conns -Query 'select 1 AS one;'
[Data.DataRow[]] $rows = Get-Rows -DataAdapter $das -DataSet $ds


# Query with parameters - each ParameterTypeDictionary is a different class

# DynamoDB

# MariaDB

# MongoDB

# MySQL

$ds.Reset()

[Collections.Generic.Dictionary[[string], [MySql.Data.MySqlClient.MySqlDbType]]] $params4 = New-Object -TypeName 'Collections.Generic.Dictionary[[string], [MySql.Data.MySqlClient.MySqlDbType]]'
if ($?) {
[Data.Common.DbDataAdapter[]] $da4 = New-DataAdapter -Connection $mysqlConn -Query 'select 1 AS one;' -ParameterTypeDictionary $params4
[Data.DataRow[]] $rows = Get-Rows -DataAdapter $da4 -DataSet $ds
Write-Warning -Message 'MySQL'
$rows | % {
   [Data.DataRow] $row = $_
   Write-Warning -Message $row
}
}

# Oracle

# PostgreSQL

$ds.Reset()

[Collections.Generic.Dictionary[[string], [Data.DbType]]] $params6 = New-Object -TypeName 'Collections.Generic.Dictionary[[string], [Data.DbType]]'
[Data.Common.DbDataAdapter[]] $da6 = New-DataAdapter -Connection $postgresqlConn -Query 'select 1 AS one;' -ParameterTypeDictionary $params6
[Data.DataRow[]] $rows = Get-Rows -DataAdapter $da6 -DataSet $ds
Write-Warning -Message 'PostgreSQL'
$rows | Format-Table -AutoSize
$da6.Dispose()

# SQLite

$ds.Reset()

[Collections.Generic.Dictionary[[string], [Data.DbType]]] $params7 = New-Object -TypeName 'Collections.Generic.Dictionary[[string], [Data.DbType]]'
[Data.Common.DbDataAdapter[]] $da7 = New-DataAdapter -Connection $sqliteConn -Query 'select 1 AS one;' -ParameterTypeDictionary $params7
[Data.DataRow[]] $rows = Get-Rows -DataAdapter $da7 -DataSet $ds
Write-Warning -Message 'SQLite'
$rows | Format-Table -AutoSize
$da7.Dispose()

# SQL Server

$ds.Reset()

[Collections.Generic.Dictionary[[string], [ValueTuple[[Data.SqlDbType], [int]]]]] $params8 = New-Object -TypeName 'Collections.Generic.Dictionary[[string], [ValueTuple[[Data.SqlDbType], [int]]]]'
$params8['@gt_dbid'] = [ValueTuple]::Create([System.Data.SqlDbType]::Int, -1)
$params8['@not_dbname'] = [ValueTuple]::Create([System.Data.SqlDbType]::NVarChar, 128)
[Data.Common.DbDataAdapter[]] $da8 = New-DataAdapter -Connection $sqlserverConn -Query 'select db.[name] [database_name] from [sys].[databases] db where db.[database_id] > @gt_dbid and db.[name] != @not_dbname;' -ParameterTypeDictionary $params8
$da8.SelectCommand.Parameters['@gt_dbid'].Value = 4
$da8.SelectCommand.Parameters['@not_dbname'].Value = 'ReportServerTempDB'
[Data.DataRow[]] $rows = Get-Rows -DataAdapter $da8 -DataSet $ds
Write-Warning -Message 'SQL Server'
$rows | Format-Table -AutoSize
$da8.Dispose()


# Can't call New-DataAdapter with parameters from different DBMS / ParameterTypeDictionary classes

$ds.Reset()

[Collections.Generic.Dictionary[[string], [ValueTuple[[Data.DbType], [int]]]]] $params = New-Object -TypeName 'Collections.Generic.Dictionary[[string], [ValueTuple[[Data.DbType], [int]]]]'
[Data.Common.DbDataAdapter[]] $das = New-DataAdapter -Connection $conns -Query 'select 1 AS one;' -ParameterTypeDictionary $params
[Data.DataRow[]] $rows = Get-Rows -DataAdapter $das -DataSet $ds
Write-Warning -Message 'All DBMS'
$rows | Format-Table -AutoSize
$das | % {
   $_.Dispose()
}
