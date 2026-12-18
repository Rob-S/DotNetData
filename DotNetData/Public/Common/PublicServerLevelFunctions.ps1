<# DotNetData/Public/Common/PublicServerLevelFunctions.ps1


Users / Roles and Permissions can be at the server / instance level, database level, or both, depending on the DBMS.


Database    Users / Roles Scope     Permissions Scope    How It Works
--------    -------------------     -----------------    ------------
DynamoDB    Account / Cloud         Account / Cloud      Serverless cloud service with no database-level logins.
            IAM                     IAM                  AWS IAM users and roles receive JSON policies controlling access to tables and items.
MongoDB     Both                    Both                 Users are created inside a specific authentication database (often admin),
            admin vs. target DB     Database & Cluster   but can be granted roles spanning other databases or the entire cluster.
MySQL       Server                  Both                 User accounts are stored globally ('user'@'host'),
 / MariaDB  Global                  Global & Database    with privileges assigned globally (*.*) or scoped to specific databases, tables, or columns (db.*).
Oracle      Both                    Both                 Modern multitenant Oracle uses Common Users at the server/container (CDB) level
            Common vs. Local        Container & PDB      and Local Users inside individual Pluggable Databases (PDBs).
PostgreSQL  Server - Roles only     Both                 Roles exist globally across the entire cluster,
            Cluster-wide            Cluster & Database   while privileges apply to cluster-level actions (CREATEDB) or specific databases, schemas, and tables.
SQLite      Neither (OS Level)      Neither              Serverless file engine with no internal user accounts.
            OS Level                OS File Level        Access is controlled strictly by operating system file permissions.
SQL Server  Both                    Both                 Separates server-level Logins (authentication) from database-level Users (authorization),
            Server and Database     Server and Database  though Contained Databases allow DB-only users.
            Logins vs. Users

#>


[int] $Script:DefaultCommandTimeout = 30
[int] $Script:LongCommandTimeout = 600


<# Databases
#>

function New-DataAdapterForDatabases {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.Common.DbDataAdapter[]], [Management.Automation.CallStackFrame])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Position = 1, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CommandTimeout = $Script:DefaultCommandTimeout,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Management.Automation.CallStackFrame] $sqlStatementLocation = $NULL

      [Collections.Generic.List[Data.Common.DbDataAdapter]] $dataAdapterList = New-Object -TypeName 'Collections.Generic.List[Data.Common.DbDataAdapter]'
      [bool] $first = $true
      [Type] $firstConnType = $null
      [int] $nConnections = 0
      [bool] $allConnectionsAreSameType = $true

   } # Begin

   Process {

      foreach ($conn in $Connection) {
         $nConnections += 1

         [Management.Automation.CallStackFrame] $sqlStatementLocation = (gcs)[0]; [Data.Common.DbDataAdapter] $da = switch -Exact ($conn.GetType()) {
            'Npgsql.NpgsqlConnection' {
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -Query @'
select ...;
'@
            }
            'System.Data.SqlClient.SqlConnection' {
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -Query @'
select cast(ServerProperty('ServerName') as nvarchar(128)) [ServerName],
   db.[database_id],
   db.[name] [database_name],
   db.[state],
   db.[state_desc]
from [sys].[databases] db
order by case
      when db.[database_id] <= 4 then db.[database_id]
      else 99
   end asc,
   lower(db.[name]) collate Latin1_General_BIN asc;
'@
            }
            'System.Data.SQLite.SQLiteConnection' {
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -Query @'
select ...;
'@
            }
            default {
            # Error Message with location in this module
               [string[]] $msgs = @(
                  "$($MyInvocation.MyCommand.Name): Connection.Type '$($conn.GetType())' not recognized"
                  Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
               )
               [string] $activity = "switch ('$($conn.GetType())')"
               Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity 'switch ($conn.GetType())' -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module File'
            }
         } # switch ($conn.GetType())

         $dataAdapterList.Add($da)

      } # foreach ($conn in $Connection)

   } # Process

   End {

      if ($nConnections -eq 2 -and $allConnectionsAreSameType) {
         [string[]] $matchColumns = 'lower_database_type_and_id_or_name', 'class_with_desc', 'lower_securable_schema_name', 'lower_securable_name', 'lower_column_name', 'grantee_type', 'lower_grantee_name', 'permission_name'
         [string[]] $compareColumns = 'major_type', 'securable_type', 'securable_type_desc', 'securable_qualified_name', 'owner_name', 'owner_type', 'owner_type_desc', 'owner_is_fixed_role', 'owner_authentication_type', 'owner_authentication_type_desc', 'state', 'state_desc', 'grantee_name', 'grantee_type', 'grantee_type_desc', 'grantee_is_fixed_role', 'grantee_authentication_type', 'grantee_authentication_type_desc', 'grantor_name', 'grantor_type', 'grantor_type_desc', 'grantor_is_fixed_role', 'grantor_authentication_type', 'grantor_authentication_type_desc'
         return $dataAdapterList, $sqlStatementLocation, $matchColumns, $compareColumns
      }
      else {
         return $dataAdapterList, $sqlStatementLocation
      }

   } # End

} # function New-DataAdapterForDatabases


function Get-Databases {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Collections.Generic.List[PSObject]])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Position = 1, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CommandTimeout = $Script:DefaultCommandTimeout,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Management.Automation.CallStackFrame] $sqlStatementLocation = $NULL

      [Data.DataSet] $ds1 = New-DataSet
      [Collections.Generic.List[PSObject]] $list = New-Object -TypeName 'Collections.Generic.List[PSObject]'

      [Data.DataRow] $row1 = $null
      [Object] $obj = $null
         # to avoid "Cannot overwrite variable row1 because the variable has been optimized."

   }
   Process {

      [Data.Common.DbDataAdapter[]] $dataAdapters, [Management.Automation.CallStackFrame] $sqlStatementLocation = New-DataAdapterForDatabases -Connection $Connection -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount
      $dataAdapters | % {
         [Data.Common.DataAdapter] $da1 = $_
         if ($null -ne $da1) {
            [string] $dbms = Get-DBMS -InputObject $da1
            [string] $dataSource = (Get-DataSourceNameOrAddress $da1).Split('.')[0]
            Try {
               [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; switch -Exact ($dbms) {
                  'SQL Server' {
                     [Data.DataRow[]] $rows1 = Get-Rows -DataAdapter $da1 -DataSet $ds1 -SQLStatementLocation $sqlStatementLocation -CallStackCount $CallStackCount
                     if ($rows1.Count -eq 0) {
                        Write-Warning -Message "No rows returned from $($da1.SelectCommand.Connection.DataSource) `"$($da1.SelectCommand.CommandText)`""
                     }
                     $rows1 | % {
                        $row1 = $_
                        [boolean] $isSystemDatabase = $row1.database_id -le 4
                        $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                           'DBMS'             = $dbms
                           'DataSource'       = $dataSource
                           'DatabaseName'     = $row1.database_name
                           'IsSystemDatabase' = $isSystemDatabase
                           'State'            = $row1.State
                           'State_Desc'       = $row1.State_Desc
                        })
                        [void] $list.Add($obj)
                     } # % $rows1
                  } # 'SQL Server'
                  default {
                  # Error Message with location in this module
                     [string[]] $msgs = @(
                        "DBMS '${dbms}' not recognized"
                        Get-CallStackFunctionAndLocation -CallStackCount $CallStackCount
                     )
                     [string] $activity = "switch ('${dbms}')"
                     Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity $activity -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module'
                  } # default
               } # switch ($dbms) {
            } # Try
            Catch {
               [Management.Automation.ErrorRecord] $er1 = $_
               Write-Error -ErrorRecord $er1 -CategoryActivity $er1.CategoryInfo.Activity -CategoryTargetName $er1.CategoryInfo.TargetName -CategoryTargetType $er1.CategoryInfo.TargetType
            } # Catch
            Finally {
               $da1.Dispose()
               [Data.Common.DbDataAdapter] $da1 = $NULL
            } # Finally
         } # if ($null -ne $da1)
      } # % $dataAdapters

   } # Process

   End {
      $ds1.Dispose()
      [Data.DataSet] $ds1 = $null
      return $list
   } # End

} # function Get-Databases


<# ServerProperties - Wide Format
#>

function New-DataAdapterForServerProperties {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.Common.DbDataAdapter[]], [Management.Automation.CallStackFrame])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Position = 1, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CommandTimeout = $Script:DefaultCommandTimeout,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Collections.Generic.List[Data.Common.DbDataAdapter]] $dataAdapterList = New-Object -TypeName 'Collections.Generic.List[Data.Common.DbDataAdapter]'
      [bool] $first = $true
      [Type] $firstConnType = $null
      [int] $nConnections = 0
      [bool] $allConnectionsAreSameType = $true

   } # Begin

   Process {

      foreach ($conn in $Connection) {
         $nConnections += 1

         [Management.Automation.CallStackFrame] $sqlStatementLocation = (gcs)[0]; [Data.Common.DbDataAdapter] $da = switch -Exact ($conn.GetType()) {
            'Npgsql.NpgsqlConnection' {
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -Query @'
select version(), current_database();
'@
            }
            'System.Data.SqlClient.SqlConnection' {
# [sys].[dm_os_host_info] added in SQL Server 2019, Major version 14
               [int] $majorVersion = ([version] $conn.ServerVersion).Major
               if ($majorVersion -lt 14) {
                  New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -Query @'
select cast(ServerProperty('ServerName') as nvarchar(128)) [ServerName],
   ServerProperty('MachineName') [MachineName],
   ServerProperty('ComputerNamePhysicalNetBIOS') [ComputerNamePhysicalNetBIOS],
   ServerProperty('InstanceName') [InstanceName],
   N'Microsoft' [Vendor],
   N'SQL Server' [Product],
   ServerProperty('ProductVersion') [ProductVersion],
   ServerProperty('ProductMajorVersion') [ProductMajorVersion],
   ServerProperty('ProductMinorVersion') [ProductMinorVersion],
   ServerProperty('ProductLevel') [ProductLevel],
   ServerProperty('ProductUpdateType') [ProductUpdateType],
   ServerProperty('ProductUpdateLevel') [ProductUpdateLevel],
   ServerProperty('ProductBuildType') [ProductBuildType],
   ServerProperty('ProductUpdateReference') [ProductUpdateReference],
   ServerProperty('ProductBuild') [ProductBuild],
   ServerProperty('Edition') [Edition],
   ServerProperty('EngineEdition') [EngineEdition],
   ServerProperty('IsIntegratedSecurityOnly') [IsIntegratedSecurityOnly],
   ServerProperty('IsExternalAuthenticationOnly') [IsExternalAuthenticationOnly],
   ServerProperty('Collation') [Collation],
   ServerProperty('SqlCharSetName') [SqlCharSetName],
   ServerProperty('SqlSortOrder') [SqlSortOrder],
   ServerProperty('ComparisonStyle') [ComparisonStyle],
   ServerProperty('IsLocalDB') [IsLocalDB],
   ServerProperty('IsClustered') [IsClustered],
   ServerProperty('IsHadrEnabled') [IsHadrEnabled],
   ServerProperty('InstanceDefaultDataPath') [InstanceDefaultDataPath],
   ServerProperty('InstanceDefaultLogPath') [InstanceDefaultLogPath],
   ServerProperty('InstanceDefaultBackupPath') [InstanceDefaultBackupPath],
   ServerProperty('IsSingleUser') [IsSingleUser],
   ServerProperty('PathSeparator') [PathSeparator];
'@
               }
               else { # SQL Server 2019+
                  New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -Query @'
select cast(ServerProperty('ServerName') as nvarchar(128)) [ServerName],
   ServerProperty('MachineName') [MachineName],
   ServerProperty('ComputerNamePhysicalNetBIOS') [ComputerNamePhysicalNetBIOS],
   ServerProperty('InstanceName') [InstanceName],
   N'Microsoft' [Vendor],
   N'SQL Server' [Product],
   ServerProperty('ProductVersion') [ProductVersion],
   ServerProperty('ProductMajorVersion') [ProductMajorVersion],
   ServerProperty('ProductMinorVersion') [ProductMinorVersion],
   ServerProperty('ProductLevel') [ProductLevel],
   ServerProperty('ProductUpdateType') [ProductUpdateType],
   ServerProperty('ProductUpdateLevel') [ProductUpdateLevel],
   ServerProperty('ProductBuildType') [ProductBuildType],
   ServerProperty('ProductUpdateReference') [ProductUpdateReference],
   ServerProperty('ProductBuild') [ProductBuild],
   ServerProperty('Edition') [Edition],
   ServerProperty('EngineEdition') [EngineEdition],
   ServerProperty('IsIntegratedSecurityOnly') [IsIntegratedSecurityOnly],
   ServerProperty('IsExternalAuthenticationOnly') [IsExternalAuthenticationOnly],
   ServerProperty('Collation') [Collation],
   ServerProperty('SqlCharSetName') [SqlCharSetName],
   ServerProperty('SqlSortOrder') [SqlSortOrder],
   ServerProperty('ComparisonStyle') [ComparisonStyle],
   ServerProperty('IsLocalDB') [IsLocalDB],
   ServerProperty('IsClustered') [IsClustered],
   ServerProperty('IsHadrEnabled') [IsHadrEnabled],
   ServerProperty('InstanceDefaultDataPath') [InstanceDefaultDataPath],
   ServerProperty('InstanceDefaultLogPath') [InstanceDefaultLogPath],
   ServerProperty('InstanceDefaultBackupPath') [InstanceDefaultBackupPath],
   ServerProperty('IsSingleUser') [IsSingleUser],
   ServerProperty('PathSeparator') [PathSeparator],
   dohi.[host_platform],
   dohi.[host_release],
   dohi.[host_distribution]
from [sys].[dm_os_host_info] dohi;
'@
               }
            }
            'System.Data.SQLite.SQLiteConnection' {
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -Query 'select seq, name, file, auto_vacuum, cache_size, freelist_count, journal_mode, max_page_count, page_count, page_size from pragma_database_list(), pragma_auto_vacuum(), pragma_cache_size(), pragma_freelist_count(), pragma_journal_mode(), pragma_max_page_count(), pragma_page_count(), pragma_page_size() where seq = 0;'
            }
            default {
            # Error Message with location in this module
               [string[]] $msgs = @(
                  "$($MyInvocation.MyCommand.Name): Connection.Type '$($conn.GetType())' not recognized"
                  Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
               )
               [string] $activity = "switch ('$($conn.GetType())')"
               Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity 'switch ($conn.GetType())' -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module File'
            }
         } # switch ($conn.GetType())

         $dataAdapterList.Add($da)

      } # foreach ($conn in $Connection)

   } # Process

   End {

      if ($nConnections -eq 2 -and $allConnectionsAreSameType) {
         [string[]] $matchColumns = 'lower_database_type_and_id_or_name', 'class_with_desc', 'lower_securable_schema_name', 'lower_securable_name', 'lower_column_name', 'grantee_type', 'lower_grantee_name', 'permission_name'
         [string[]] $compareColumns = 'major_type', 'securable_type', 'securable_type_desc', 'securable_qualified_name', 'owner_name', 'owner_type', 'owner_type_desc', 'owner_is_fixed_role', 'owner_authentication_type', 'owner_authentication_type_desc', 'state', 'state_desc', 'grantee_name', 'grantee_type', 'grantee_type_desc', 'grantee_is_fixed_role', 'grantee_authentication_type', 'grantee_authentication_type_desc', 'grantor_name', 'grantor_type', 'grantor_type_desc', 'grantor_is_fixed_role', 'grantor_authentication_type', 'grantor_authentication_type_desc'
         return $dataAdapterList, $sqlStatementLocation, $matchColumns, $compareColumns
      }
      else {
         return $dataAdapterList, $sqlStatementLocation
      }

   } # End

} # function New-DataAdapterForServerProperties


function Get-ServerProperties {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Collections.Generic.List[PSObject]])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Data.DataSet] $ds1 = New-DataSet
      [Collections.Generic.List[PSObject]] $list = New-Object -TypeName 'Collections.Generic.List[PSObject]'

      [Data.DataRow] $row1
      [Object] $obj
         # to avoid "Cannot overwrite variable row1 because the variable has been optimized."

   }

   Process {

      [Data.Common.DbDataAdapter[]] $dataAdapters, [Management.Automation.CallStackFrame] $sqlStatementLocation = New-DataAdapterForServerProperties -Connection $Connection -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount
      [Data.Common.DataAdapter] $da1
      foreach ($da1 in $dataAdapters) {
         if ($null -ne $da1) {
            [string] $dbms = Get-DBMS -InputObject $da1
            [string] $dataSource = (Get-DataSourceNameOrAddress $da1).Split('.')[0]
            Try {
               [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; switch -Exact ($dbms) {
                  'PostgreSQL' {
                        [Data.DataRow[]] $rows1 = Get-Rows -DataAdapter $da1 -DataSet $ds1 -SQLStatementLocation $sqlStatementLocation -CallStackCount $CallStackCount
                        foreach ($row1 in $rows1) {
                           $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                              'DBMS'            = $dbms
                              'DataSource'      = $dataSource
                              'MajorVersion'    = $da1.SelectCommand.Connection.PostgreSqlVersion.Major
                              'ServerVersion'   = $da1.SelectCommand.Connection.ServerVersion
                              'VersionString'   = $row1.version
                              'CurrentDatabase' = $row1.current_database
                           })
                        } # % $rows1
                        [void] $list.Add($obj)
                  } # 'PostgreSQL'
                  'SQL Server' {
                     [int] $majorVersion = ([version] $da1.SelectCommand.Connection.ServerVersion).Major
                     [Data.DataRow[]] $rows1 = Get-Rows -DataAdapter $da1 -DataSet $ds1 -SQLStatementLocation $sqlStatementLocation -CallStackCount $CallStackCount
                     $rows1 | % {
                        $row1 = $_
                        $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                           'DBMS'                         = $dbms
                           'DataSource'                   = $dataSource
                           'MajorVersion'                 = $majorVersion
                           'ServerVersion'                = $da1.SelectCommand.Connection.ServerVersion
#                           'PacketSize'                   = $da1.SelectCommand.Connection.PacketSize
                           'CurrentDatabase'              = $da1.SelectCommand.Connection.Database
                           'ServerName'                   = $row1.ServerName
                           'MachineName'                  = $row1.MachineName
                           'ComputerName'                 = $row1.ComputerNamePhysicalNetBIOS
                           'InstanceName'                 = $row1.InstanceName
                           'Vendor'                       = $row1.Vendor
                           'Product'                      = $row1.Product
                           'ProductVersion'               = $row1.ProductVersion
                           'ProductMajorVersion'          = $row1.ProductMajorVersion
                           'ProductMinorVersion'          = $row1.ProductMinorVersion
                           'ProductLevel'                 = $row1.ProductLevel
                           'ProductUpdateType'            = $row1.ProductUpdateType
                           'ProductUpdateLevel'           = $row1.ProductUpdateLevel
                           'ProductBuildType'             = $row1.ProductBuildType
                           'ProductUpdateReference'       = $row1.ProductUpdateReference
                           'ProductBuild'                 = $row1.ProductBuild
                           'Edition'                      = $row1.Edition
                           'EngineEdition'                = $row1.EngineEdition
                           'IsIntegratedSecurityOnly'     = $row1.IsIntegratedSecurityOnly
                           'IsExternalAuthenticationOnly' = $row1.IsExternalAuthenticationOnly
                           'Collation'                    = $row1.Collation
                           'SqlCharSetName'               = $row1.SqlCharSetName
                           'SqlSortOrder'                 = $row1.SqlSortOrder
                           'ComparisonStyle'              = $row1.ComparisonStyle
                           'IsLocalDB'                    = $row1.IsLocalDB
                           'IsClustered'                  = $row1.IsClustered
                           'IsHadrEnabled'                = $row1.IsHadrEnabled
                           'InstanceDefaultDataPath'      = $row1.InstanceDefaultDataPath
                           'InstanceDefaultLogPath'       = $row1.InstanceDefaultLogPath
                           'InstanceDefaultBackupPath'    = $row1.InstanceDefaultBackupPath
                           'IsSingleUser'                 = $row1.IsSingleUser
                           'PathSeparator'                = $row1.PathSeparator
                           'host_platform'                = $null
                           'host_release'                 = $null
                           'host_distribution'            = $null
                        })
                        if ($majorVersion -ge 14) {
                           $obj.'host_platform'           = $row1.host_platform
                           $obj.'host_release'            = $row1.host_release
                           $obj.'host_distribution'       = $row1.host_distribution
                        }
                     } # % $rows1
                     [void] $list.Add($obj)
                  } # 'SQL Server'
                  'SQLite' {
                     [string] $dataSource1 = Get-DataSourceNameOrAddress -InputObject $da1
                     [Data.DataRow[]] $rows1 = Get-Rows -DataAdapter $da1 -DataSet $ds1 -SQLStatementLocation $sqlStatementLocation -CallStackCount $CallStackCount
                     $rows1 | % {
                        $row1 = $_
                        $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                           'DBMS'                         = $dbms
                           'DataSource'                   = $dataSource1
                           'seq'                          = $row1.seq
                           'name'                         = $row1.name
                           'file'                         = $row1.file
                           'auto_vacuum'                  = $row1.auto_vacuum
                           'cache_size'                   = $row1.cache_size
                           'freelist_count'               = $row1.freelist_count
                           'journal_mode'                 = $row1.journal_mode
                           'max_page_count'               = $row1.max_page_count
                           'page_count'                   = $row1.page_count
                           'page_size'                    = $row1.page_size
                        })
                     } # % $rows1
                     [void] $list.Add($obj)
                  } # 'SQLite'
                  default {
                  # Error Message with location in this module
                     [string[]] $msgs = @(
                        "DBMS '${dbms}' not recognized"
                        Get-CallStackFunctionAndLocation -CallStackCount $CallStackCount
                     )
                     [string] $activity = "switch ('${dbms}')"
                     Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity $activity -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module'
                  } # default
               } # switch ($dbms) {
            } # Try
            Catch {
               [Management.Automation.ErrorRecord] $er1 = $_
               Write-Error -ErrorRecord $er1 -CategoryActivity $er1.CategoryInfo.Activity -CategoryTargetName $er1.CategoryInfo.TargetName -CategoryTargetType $er1.CategoryInfo.TargetType
            } # Catch
            Finally {
               $da1.Dispose()
               [Data.Common.DbDataAdapter] $da1 = $NULL
            } # Finally
         } # if ($null -ne $da1)
      } # % $dataAdapters

   } # Process

   End {
      $ds1.Dispose()
      [Data.DataSet] $ds1 = $null
#      $list | Select-Object -Property 'DBMS', 'DataSource', 'MajorVersion', 'ServerVersion', 'CurrentDatabase', 'ServerName', 'MachineName', 'ComputerName', 'InstanceName', 'Vendor', 'Product', 'ProductLevel', 'ProductUpdateType', 'ProductUpdateLevel', 'ProductBuildType', 'ProductUpdateReference', 'ProductVersion', 'ProductMajorVersion', 'ProductMinorVersion', 'ProductBuild', 'Edition', 'EngineEdition', 'IsIntegratedSecurityOnly', 'IsExternalAuthenticationOnly', 'Collation', 'SqlCharSetName', 'SqlSortOrder', 'ComparisonStyle', 'IsLocalDB', 'IsClustered', 'IsHadrEnabled', 'InstanceDefaultDataPath', 'InstanceDefaultLogPath', 'InstanceDefaultBackupPath', 'IsSingleUser', 'PathSeparator', 'host_platform', 'host_release', 'host_distribution' | Write-Output
      return $list
   }

} # function Get-ServerProperties


<# Server Configuration Parameters - Long Format

Database          Source                              How Settings Are Viewed & Changed
--------          ------                              ---------------------------------
DynamoDB          AWS Console / API / CLI             No database parameters to tune. Managed via table-level cloud settings (e.g., DescribeTable, capacity modes, TTL).
MongoDB           getParameter (Admin Command)        View via db.adminCommand({ getParameter: "*" }). Change via setParameter or mongod.conf.
MySQL / MariaDB   GLOBAL_VARIABLES / SHOW VARIABLES   View via SHOW GLOBAL VARIABLES or performance_schema.global_variables. Change via SET GLOBAL or my.cnf.
Oracle            V$PARAMETER / V$SPPARAMETER         View via SELECT * FROM V$PARAMETER or SHOW PARAMETER. Change via ALTER SYSTEM SET.
PostgreSQL        pg_settings (System View)           View via SELECT * FROM pg_settings or SHOW ALL. Change via ALTER SYSTEM SET or postgresql.conf.
SQLite            PRAGMA Statements                   View and change per connection using PRAGMA commands (e.g., PRAGMA cache_size;). No persistent server config.
SQL Server        Server Property                     View via SELECT ServerProperty(...).                
                  sys.configurations (System View)    View via SELECT * FROM sys.configurations. Change via sp_configure and RECONFIGURE.

#>

function New-DataAdapterForServerConfigurationParameters {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.Common.DbDataAdapter[]], [Management.Automation.CallStackFrame])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Position = 1, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CommandTimeout = $Script:DefaultCommandTimeout,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Management.Automation.CallStackFrame] $sqlStatementLocation = $NULL

      [Collections.Generic.List[Data.Common.DbDataAdapter]] $dataAdapterList = New-Object -TypeName 'Collections.Generic.List[Data.Common.DbDataAdapter]'
      [bool] $first = $true
      [Type] $firstConnType = $null
      [int] $nConnections = 0
      [bool] $allConnectionsAreSameType = $true

   } # Begin

   Process {

      foreach ($conn in $Connection) {
         $nConnections += 1

         [Management.Automation.CallStackFrame] $sqlStatementLocation = (gcs)[0]; [Data.Common.DbDataAdapter] $da = switch -Exact ($conn.GetType()) {
            'Npgsql.NpgsqlConnection' {
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -Query @'
select version(), current_database();
'@
            }
            'System.Data.SqlClient.SqlConnection' {
# sys.dm_os_host_info added in SQL Server 2019, Major version 14
               [int] $majorVersion = ([version] $conn.ServerVersion).Major
               if ($majorVersion -lt 14) {
                  New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -Query @'
select cast(ServerProperty('ServerName') as nvarchar(128)) [ServerName],
   scp.[Type],
   scp.[Seq],
   lower(scp.[Parameter_Name]) [lower_Property_Name],
   scp.[Parameter_Name],
   scp.[Value],
   scp.[Minimum_Value],
   scp.[Maximum_Value],
   scp.[Value_In_Use],
   scp.[Description],
   scp.[Is_Dynamic],
   scp.[Is_Advanced]
from (
select N'System Function' [Type],
   1 [Seq],
   N'@@SERVERNAME' [Parameter_Name],
   @@SERVERNAME [Value],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   @@SERVERNAME [Value_In_Use],
   N'Local server name' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'System Function' [Type],
   2 [Seq],
   N'@@SERVICENAME' [Parameter_Name],
   @@SERVICENAME [Value],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   @@SERVICENAME [Value_In_Use],
   N'Name of the registry key under which SQL Server is running (MSSQLSERVER for default instance; specific instance name for a named instance)' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'System Function' [Type],
   3 [Seq],
   N'@@VERSION' [Parameter_Name],
   @@VERSION [Value],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   @@VERSION [Value_In_Use],
   N'Multi-line string containing the SQL Server version, processor architecture, build date, and host operating system version' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'System Function' [Type],
   4 [Seq],
   N'@@MAX_CONNECTIONS' [Parameter_Name],
   @@MAX_CONNECTIONS [Value],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   @@MAX_CONNECTIONS [Value_In_Use],
   N'Maximum number of simultaneous user connections allowed on the SQL Server instance' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'System Function' [Type],
   5 [Seq],
   N'@@MAX_PRECISION' [Parameter_Name],
   @@MAX_PRECISION [Value],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   @@MAX_PRECISION [Value_In_Use],
   N'Precision level currently set for decimal and numeric data types on the server (typically 38)' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'System Function' [Type],
   6 [Seq],
   N'@@TIMETICKS' [Parameter_Name],
   @@TIMETICKS [Value],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   @@TIMETICKS [Value_In_Use],
   N'Number of microseconds per tick' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'System Function' [Type],
   7 [Seq],
   N'@@LANGID' [Parameter_Name],
   @@LANGID [Value],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   @@LANGID [Value_In_Use],
   N'Local language identifier (ID) of the language currently in use' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'System Function' [Type],
   8 [Seq],
   N'@@LANGUAGE' [Parameter_Name],
   @@LANGUAGE [Value],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   @@LANGUAGE [Value_In_Use],
   N'Name of the language currently in use for the session' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   1 [Seq],
   N'ServerName' [Parameter_Name],
   cast(ServerProperty('ServerName') as nvarchar(128)) [ServerName],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   cast(ServerProperty('ServerName') as nvarchar(128)) [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   2 [Seq],
   N'MachineName' [Parameter_Name],
   ServerProperty('MachineName') [MachineName],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('MachineName') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   3 [Seq],
   N'ComputerNamePhysicalNetBIOS' [Parameter_Name],
   ServerProperty('ComputerNamePhysicalNetBIOS') [ComputerNamePhysicalNetBIOS],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ComputerNamePhysicalNetBIOS') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   4 [Seq],
   N'InstanceName' [Parameter_Name],
   ServerProperty('InstanceName') [InstanceName],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('InstanceName') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   5 [Seq],
   N'Vendor' [Parameter_Name],
   N'Microsoft' [Vendor],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   N'Microsoft'  [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   6 [Seq],
   N'Product' [Parameter_Name],
   N'SQL Server' [Product],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   N'SQL Server'  [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   7 [Seq],
   N'ProductVersion' [Parameter_Name],
   ServerProperty('ProductVersion') [ProductVersion],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductVersion') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   8 [Seq],
   N'ProductMajorVersion' [Parameter_Name],
   ServerProperty('ProductMajorVersion') [ProductMajorVersion],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductMajorVersion') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   9 [Seq],
   N'ProductMinorVersion' [Parameter_Name],
   ServerProperty('ProductMinorVersion') [ProductMinorVersion],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductMinorVersion') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   10 [Seq],
   N'ProductLevel' [Parameter_Name],
   ServerProperty('ProductLevel') [ProductLevel],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductLevel') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   11 [Seq],
   N'ProductUpdateType' [Parameter_Name],
   ServerProperty('ProductUpdateType') [ProductUpdateType],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductUpdateType') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   12 [Seq],
   N'ProductUpdateLevel' [Parameter_Name],
   ServerProperty('ProductUpdateLevel') [ProductUpdateLevel],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductUpdateLevel') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   13 [Seq],
   N'ProductBuildType' [Parameter_Name],
   ServerProperty('ProductBuildType') [ProductBuildType],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductBuildType') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   14 [Seq],
   N'ProductUpdateReference' [Parameter_Name],
   ServerProperty('ProductUpdateReference') [ProductUpdateReference],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductUpdateReference') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   15 [Seq],
   N'ProductBuild' [Parameter_Name],
   ServerProperty('ProductBuild') [ProductBuild],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductBuild') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   16 [Seq],
   N'Edition' [Parameter_Name],
   ServerProperty('Edition') [Edition],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('Edition') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   17 [Seq],
   N'EngineEdition' [Parameter_Name],
   ServerProperty('EngineEdition') [EngineEdition],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('EngineEdition') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   18 [Seq],
   N'IsIntegratedSecurityOnly' [Parameter_Name],
   ServerProperty('IsIntegratedSecurityOnly') [IsIntegratedSecurityOnly],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('IsIntegratedSecurityOnly') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   19 [Seq],
   N'IsExternalAuthenticationOnly' [Parameter_Name],
   ServerProperty('IsExternalAuthenticationOnly') [IsExternalAuthenticationOnly],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('IsExternalAuthenticationOnly') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   20 [Seq],
   N'Collation' [Parameter_Name],
   ServerProperty('Collation') [Collation],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('Collation') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   21 [Seq],
   N'SqlCharSetName' [Parameter_Name],
   ServerProperty('SqlCharSetName') [SqlCharSetName],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('SqlCharSetName') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   22 [Seq],
   N'SqlSortOrder' [Parameter_Name],
   ServerProperty('SqlSortOrder') [SqlSortOrder],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('SqlSortOrder') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   23 [Seq],
   N'ComparisonStyle' [Parameter_Name],
   ServerProperty('ComparisonStyle') [ComparisonStyle],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ComparisonStyle') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   24 [Seq],
   N'IsLocalDB' [Parameter_Name],
   ServerProperty('IsLocalDB') [IsLocalDB],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('IsLocalDB') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   25 [Seq],
   N'IsClustered' [Parameter_Name],
   ServerProperty('IsClustered') [IsClustered],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('IsClustered') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   26 [Seq],
   N'IsHadrEnabled' [Parameter_Name],
   ServerProperty('IsHadrEnabled') [IsHadrEnabled],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('IsHadrEnabled') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   27 [Seq],
   N'InstanceDefaultDataPath' [Parameter_Name],
   ServerProperty('InstanceDefaultDataPath') [InstanceDefaultDataPath],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('InstanceDefaultDataPath') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   28 [Seq],
   N'InstanceDefaultLogPath' [Parameter_Name],
   ServerProperty('InstanceDefaultLogPath') [InstanceDefaultLogPath],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('InstanceDefaultLogPath') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   29 [Seq],
   N'InstanceDefaultBackupPath' [Parameter_Name],
   ServerProperty('InstanceDefaultBackupPath') [InstanceDefaultBackupPath],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('InstanceDefaultBackupPath') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   30 [Seq],
   N'IsSingleUser' [Parameter_Name],
   ServerProperty('IsSingleUser') [IsSingleUser],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('IsSingleUser') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   31 [Seq],
   N'PathSeparator' [Parameter_Name],
   ServerProperty('PathSeparator') [PathSeparator],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('PathSeparator') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   sc.[configuration_id],
   sc.[name],
   sc.[value],
   sc.[minimum],
   sc.[maximum],
   sc.[value_in_use],
   sc.[description],
   sc.[is_dynamic],
   sc.[is_advanced]
from [sys].[configurations] sc
) scp
order by scp.[Type] asc,
   scp.[Seq] asc,
   scp.[is_advanced] asc,
   lower(scp.[Parameter_Name]) collate Latin1_General_BIN asc;
'@
               }
               else { # SQL Server 2019+
<#
ADD?
• sys.servers: A catalog view that lists all linked and local servers, including the local server's configured name, product name, and data source settings (WHERE server_id = 0 targets the local instance).
• sys.configurations: Displays every server-wide configuration setting (such as max degree of parallelism or remote access) along with its minimum, maximum, configured, and active values.
• sys.dm_os_sys_info: A Dynamic Management View (DMV) that returns host hardware details, including logical CPU count, physical memory, and the exact timestamp of the last SQL Server restart.
• sys.dm_os_host_info: Returns details about the underlying operating system, supporting both Windows and Linux hosts (such as OS platform, distribution, and release).
• sys.dm_server_services: Shows information about the SQL Server, Full-Text, and SQL Server Agent services, including startup type, current status, and service account names.
#>
                  New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -Query @'
select cast(ServerProperty('ServerName') as nvarchar(128)) [ServerName],
   scp.[Type],
   scp.[Seq],
   lower(scp.[Parameter_Name]) [lower_Property_Name],
   scp.[Parameter_Name],
   scp.[Value],
   scp.[Minimum_Value],
   scp.[Maximum_Value],
   scp.[Value_In_Use],
   scp.[Description],
   scp.[Is_Dynamic],
   scp.[Is_Advanced]
from (
select N'System Function' [Type],
   1 [Seq],
   N'@@SERVERNAME' [Parameter_Name],
   @@SERVERNAME [Value],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   @@SERVERNAME [Value_In_Use],
   N'Local server name' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'System Function' [Type],
   2 [Seq],
   N'@@SERVICENAME' [Parameter_Name],
   @@SERVICENAME [Value],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   @@SERVICENAME [Value_In_Use],
   N'Name of the registry key under which SQL Server is running (MSSQLSERVER for default instance; specific instance name for a named instance)' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'System Function' [Type],
   3 [Seq],
   N'@@VERSION' [Parameter_Name],
   @@VERSION [Value],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   @@VERSION [Value_In_Use],
   N'Multi-line string containing the SQL Server version, processor architecture, build date, and host operating system version' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'System Function' [Type],
   4 [Seq],
   N'@@MAX_CONNECTIONS' [Parameter_Name],
   @@MAX_CONNECTIONS [Value],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   @@MAX_CONNECTIONS [Value_In_Use],
   N'Maximum number of simultaneous user connections allowed on the SQL Server instance' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'System Function' [Type],
   5 [Seq],
   N'@@MAX_PRECISION' [Parameter_Name],
   @@MAX_PRECISION [Value],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   @@MAX_PRECISION [Value_In_Use],
   N'Precision level currently set for decimal and numeric data types on the server (typically 38)' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'System Function' [Type],
   6 [Seq],
   N'@@TIMETICKS' [Parameter_Name],
   @@TIMETICKS [Value],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   @@TIMETICKS [Value_In_Use],
   N'Number of microseconds per tick' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'System Function' [Type],
   7 [Seq],
   N'@@LANGID' [Parameter_Name],
   @@LANGID [Value],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   @@LANGID [Value_In_Use],
   N'Local language identifier (ID) of the language currently in use' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'System Function' [Type],
   8 [Seq],
   N'@@LANGUAGE' [Parameter_Name],
   @@LANGUAGE [Value],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   @@LANGUAGE [Value_In_Use],
   N'Name of the language currently in use for the session' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   1 [Seq],
   N'ServerName' [Parameter_Name],
   cast(ServerProperty('ServerName') as nvarchar(128)) [ServerName],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   cast(ServerProperty('ServerName') as nvarchar(128)) [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   2 [Seq],
   N'MachineName' [Parameter_Name],
   ServerProperty('MachineName') [MachineName],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('MachineName') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   3 [Seq],
   N'ComputerNamePhysicalNetBIOS' [Parameter_Name],
   ServerProperty('ComputerNamePhysicalNetBIOS') [ComputerNamePhysicalNetBIOS],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ComputerNamePhysicalNetBIOS') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   4 [Seq],
   N'InstanceName' [Parameter_Name],
   ServerProperty('InstanceName') [InstanceName],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('InstanceName') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   5 [Seq],
   N'Vendor' [Parameter_Name],
   N'Microsoft' [Vendor],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   N'Microsoft'  [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   6 [Seq],
   N'Product' [Parameter_Name],
   N'SQL Server' [Product],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   N'SQL Server'  [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   7 [Seq],
   N'ProductVersion' [Parameter_Name],
   ServerProperty('ProductVersion') [ProductVersion],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductVersion') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   8 [Seq],
   N'ProductMajorVersion' [Parameter_Name],
   ServerProperty('ProductMajorVersion') [ProductMajorVersion],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductMajorVersion') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   9 [Seq],
   N'ProductMinorVersion' [Parameter_Name],
   ServerProperty('ProductMinorVersion') [ProductMinorVersion],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductMinorVersion') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   10 [Seq],
   N'ProductLevel' [Parameter_Name],
   ServerProperty('ProductLevel') [ProductLevel],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductLevel') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   11 [Seq],
   N'ProductUpdateType' [Parameter_Name],
   ServerProperty('ProductUpdateType') [ProductUpdateType],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductUpdateType') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   12 [Seq],
   N'ProductUpdateLevel' [Parameter_Name],
   ServerProperty('ProductUpdateLevel') [ProductUpdateLevel],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductUpdateLevel') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   13 [Seq],
   N'ProductBuildType' [Parameter_Name],
   ServerProperty('ProductBuildType') [ProductBuildType],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductBuildType') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   14 [Seq],
   N'ProductUpdateReference' [Parameter_Name],
   ServerProperty('ProductUpdateReference') [ProductUpdateReference],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductUpdateReference') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   15 [Seq],
   N'ProductBuild' [Parameter_Name],
   ServerProperty('ProductBuild') [ProductBuild],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ProductBuild') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   16 [Seq],
   N'Edition' [Parameter_Name],
   ServerProperty('Edition') [Edition],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('Edition') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   17 [Seq],
   N'EngineEdition' [Parameter_Name],
   ServerProperty('EngineEdition') [EngineEdition],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('EngineEdition') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   18 [Seq],
   N'IsIntegratedSecurityOnly' [Parameter_Name],
   ServerProperty('IsIntegratedSecurityOnly') [IsIntegratedSecurityOnly],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('IsIntegratedSecurityOnly') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   19 [Seq],
   N'IsExternalAuthenticationOnly' [Parameter_Name],
   ServerProperty('IsExternalAuthenticationOnly') [IsExternalAuthenticationOnly],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('IsExternalAuthenticationOnly') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   20 [Seq],
   N'Collation' [Parameter_Name],
   ServerProperty('Collation') [Collation],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('Collation') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   21 [Seq],
   N'SqlCharSetName' [Parameter_Name],
   ServerProperty('SqlCharSetName') [SqlCharSetName],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('SqlCharSetName') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   22 [Seq],
   N'SqlSortOrder' [Parameter_Name],
   ServerProperty('SqlSortOrder') [SqlSortOrder],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('SqlSortOrder') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   23 [Seq],
   N'ComparisonStyle' [Parameter_Name],
   ServerProperty('ComparisonStyle') [ComparisonStyle],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('ComparisonStyle') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   24 [Seq],
   N'IsLocalDB' [Parameter_Name],
   ServerProperty('IsLocalDB') [IsLocalDB],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('IsLocalDB') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   25 [Seq],
   N'IsClustered' [Parameter_Name],
   ServerProperty('IsClustered') [IsClustered],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('IsClustered') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   26 [Seq],
   N'IsHadrEnabled' [Parameter_Name],
   ServerProperty('IsHadrEnabled') [IsHadrEnabled],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('IsHadrEnabled') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   27 [Seq],
   N'InstanceDefaultDataPath' [Parameter_Name],
   ServerProperty('InstanceDefaultDataPath') [InstanceDefaultDataPath],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('InstanceDefaultDataPath') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   28 [Seq],
   N'InstanceDefaultLogPath' [Parameter_Name],
   ServerProperty('InstanceDefaultLogPath') [InstanceDefaultLogPath],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('InstanceDefaultLogPath') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   29 [Seq],
   N'InstanceDefaultBackupPath' [Parameter_Name],
   ServerProperty('InstanceDefaultBackupPath') [InstanceDefaultBackupPath],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('InstanceDefaultBackupPath') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   30 [Seq],
   N'IsSingleUser' [Parameter_Name],
   ServerProperty('IsSingleUser') [IsSingleUser],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('IsSingleUser') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   31 [Seq],
   N'PathSeparator' [Parameter_Name],
   ServerProperty('PathSeparator') [PathSeparator],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   ServerProperty('PathSeparator') [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
union all
select N'ServerProperty' [Type],
   32 [Seq],
   N'host_platform' [Parameter_Name],
   dohi.[host_platform],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   dohi.[host_platform] [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
from [sys].[dm_os_host_info] dohi
union all
select N'ServerProperty' [Type],
   33 [Seq],
   N'host_release' [Parameter_Name],
   dohi.[host_release],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   dohi.[host_release] [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
from [sys].[dm_os_host_info] dohi
union all
select N'ServerProperty' [Type],
   34 [Seq],
   N'host_distribution' [Parameter_Name],
   dohi.[host_distribution],
   NULL [Minimum_Value],
   NULL [Maximum_Value],
   dohi.[host_distribution] [Value_In_Use],
   N'' [Description],
   NULL [Is_Dynamic],
   NULL [Is_Advanced]
from [sys].[dm_os_host_info] dohi
union all
select N'ServerProperty' [Type],
   sc.[configuration_id],
   sc.[name],
   sc.[value],
   sc.[minimum],
   sc.[maximum],
   sc.[value_in_use],
   sc.[description],
   sc.[is_dynamic],
   sc.[is_advanced]
from [sys].[configurations] sc
) scp
order by scp.[Type] asc,
   scp.[Seq] asc,
   scp.[is_advanced] asc,
   lower(scp.[Parameter_Name]) collate Latin1_General_BIN asc;
'@
               }
            }
            'System.Data.SQLite.SQLiteConnection' {
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -Query 'select seq, name, file, auto_vacuum, cache_size, freelist_count, journal_mode, max_page_count, page_count, page_size from pragma_database_list(), pragma_auto_vacuum(), pragma_cache_size(), pragma_freelist_count(), pragma_journal_mode(), pragma_max_page_count(), pragma_page_count(), pragma_page_size() where seq = 0;'
            }
            default {
            # Error Message with location in this module
               [string[]] $msgs = @(
                  "$($MyInvocation.MyCommand.Name): Connection.Type '$($conn.GetType())' not recognized"
                  Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
               )
               [string] $activity = "switch ('$($conn.GetType())')"
               Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity 'switch ($conn.GetType())' -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module File'
            }
         } # switch ($conn.GetType())

         $dataAdapterList.Add($da)

      } # foreach ($conn in $Connection)

   } # Process

   End {

      if ($nConnections -eq 2 -and $allConnectionsAreSameType) {
         [string[]] $matchColumns = 'Type', 'Seq', 'is_advanced', 'lower_Property_Name'
         [string[]] $compareColumns = 'Value', 'minimum_value', 'maximum_value', 'value_in_use', 'description', 'is_dynamic'
         return $dataAdapterList, $sqlStatementLocation, $matchColumns, $compareColumns
      }
      else {
         return $dataAdapterList, $sqlStatementLocation
      }

   } # End

} # function New-DataAdapterForServerConfigurationParameters


function Compare-ServerConfigurationParameters {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.DataRow[]])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [ValidateCount(2, 2)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Position = 2, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CommandTimeout = $Script:LongCommandTimeout,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Management.Automation.CallStackFrame] $sqlStatementLocation = $NULL

      [Collections.Generic.List[Data.Common.DbConnection]] $dbConnList = New-Object -TypeName 'Collections.Generic.List[Data.Common.DbConnection]'

   } # Begin

   Process {

      foreach ($conn in $Connection) {
         $dbConnList.Add($conn)
      }

   }

   End {

      [Data.Common.DbDataAdapter[]] $dataAdapters, [Management.Automation.CallStackFrame] $sqlStatementLocation, [string[]] $matchColumns, [string[]] $compareColumns = New-DataAdapterForServerConfigurationParameters -Connection $dbConnList -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount

      [Collections.Generic.List[object]] $objList = New-Object -TypeName 'Collections.Generic.List[object]'

      Compare-DataFromTwoDataAdapters -DataAdapters $dataAdapters -MatchColumns $matchColumns -CompareColumns $compareColumns -SQLStatementLocation $sqlStatementLocation -CallStackCount $CallStackCount `
         -WhenMatched {
            param([Data.DataRow] $row1, [Data.DataRow] $row2, [int] $same, [int] $diff)
            if ($diff -eq 0) {
               [string] $match = 'Match - Same'
               [string] $comparison = "all ${same} same, none different"
            }
            else {
               [string] $match = 'Match - Diffs'
               [string] $comparison = "${same} same, ${diff} different"
            }
            [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
               'MatchStatus'     = $match
               'Server_1'        = $servers[0]
               'ServerName_1'    = $row1['ServerName']
               'is_advanced_1'   = $row1['is_advanced']
               'name_1'          = $row1['Parameter_Name']
               'value_1'         = $row1['value']
               'minimum_value_1' = $row1['minimum_value']
               'maximum_value_1' = $row1['maximum_value']
               'value_in_use_1'  = $row1['value_in_use']
               'description_1'   = $row1['description']
               'is_dynamic_1'    = $row1['is_dynamic']
               'is_advanced_2'   = $row2['is_advanced']
               'name_2'          = $row2['Parameter_Name']
               'value_2'         = $row2['value']
               'minimum_value_2' = $row2['minimum_value']
               'maximum_value_2' = $row2['maximum_value']
               'value_in_use_2'  = $row2['value_in_use']
               'description_2'   = $row2['description']
               'is_dynamic_2'    = $row2['is_dynamic']
               'ServerName_2'    = $row2['ServerName']
               'Server_2'        = $servers[1]
               'Comparison'      = $comparison
            })
            $objList.Add($obj)
         } `
         -WhenNotMatched {
            param([int] $which, [Data.DataRow] $row)
            if ($which -eq 1) {
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'     = 'Extra / Missing'
                  'Server_1'        = $servers[0]
                  'ServerName_1'    = $row['ServerName']
                  'is_advanced_1'   = $row['is_advanced']
                  'name_1'          = $row['Parameter_Name']
                  'value_1'         = $row['value']
                  'minimum_value_1' = $row['minimum_value']
                  'maximum_value_1' = $row['maximum_value']
                  'value_in_use_1'  = $row['value_in_use']
                  'description_1'   = $row['description']
                  'is_dynamic_1'    = $row['is_dynamic']
                  'is_advanced_2'   = ''
                  'name_2'          = ''
                  'value_2'         = ''
                  'minimum_value_2' = ''
                  'maximum_value_2' = ''
                  'value_in_use_2'  = ''
                  'description_2'   = ''
                  'is_dynamic_2'    = ''
                  'ServerName_2'    = ''
                  'Server_2'        = $servers[1]
                  'Comparison'      = ''
               })
            }
            else { # $which -eq 2
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'     = 'Missing / Extra'
                  'Server_1'        = $servers[0]
                  'ServerName_1'    = ''
                  'is_advanced_1'   = ''
                  'name_1'          = ''
                  'value_1'         = ''
                  'minimum_value_1' = ''
                  'maximum_value_1' = ''
                  'value_in_use_1'  = ''
                  'description_1'   = ''
                  'is_dynamic_1'    = ''
                  'is_advanced_2'   = $row['is_advanced']
                  'name_2'          = $row['Parameter_Name']
                  'value_2'         = $row['value']
                  'minimum_value_2' = $row['minimum_value']
                  'maximum_value_2' = $row['maximum_value']
                  'value_in_use_2'  = $row['value_in_use']
                  'description_2'   = $row['description']
                  'is_dynamic_2'    = $row['is_dynamic']
                  'ServerName_2'    = $row['ServerName']
                  'Server_2'        = $servers[1]
                  'Comparison'      = ''
               })
            }
            $objList.Add($obj)
         } # -WhenNotMatched

      $dataAdapters | % {
         $_.Dispose()
      }

      return $objList

   } # End

} # function Compare-ServerConfigurationParameters


<# Server-level Users
#>

function New-DataAdapterForServerLevelUsers {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.Common.DbDataAdapter[]], [Management.Automation.CallStackFrame])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Position = 1, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CommandTimeout = $Script:DefaultCommandTimeout,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Collections.Generic.List[Data.Common.DbDataAdapter]] $dataAdapterList = New-Object -TypeName 'Collections.Generic.List[Data.Common.DbDataAdapter]'
      [bool] $first = $true
      [Type] $firstConnType = $null
      [int] $nConnections = 0
      [bool] $allConnectionsAreSameType = $true

   } # Begin

   Process {

      foreach ($conn in $Connection) {
         $nConnections += 1

         if ($first) {
            $firstConnType = $conn.GetType()
            $first = $false
         }
         elseif ($conn.GetType() -ne $firstConnType) {
            $allConnectionsAreSameType = $false
         }

         [Management.Automation.CallStackFrame] $sqlStatementLocation = (gcs)[0]; [Data.Common.DbDataAdapter] $da = switch -Exact ($conn.GetType()) {
            'System.Data.SQLite.SQLiteConnection' {
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -Query 'select ???;'
            }
            'System.Data.SqlClient.SqlConnection' {
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount -Query @'
select cast(ServerProperty('ServerName') as nvarchar(128)) [ServerName],
   sp.[type_desc],
   lower(sp.[name]) [lower_name],
   sp.[name],
   sp.[is_disabled],
   sp.[default_database_name],
   sp.[default_language_name],
   sp.[is_fixed_role]
from [master].[sys].[server_principals] sp
where sp.[type] != 'R'
   and sp.[name] not like N'##MS\_%' escape '\'
   and sp.[name] not in (N'BUILTIN\Administrators', 'NT AUTHORITY\SYSTEM', 'NT SERVICE\SQLSERVERAGENT', 'NT SERVICE\SQLTELEMETRY', 'NT SERVICE\SQLWriter', 'NT SERVICE\Winmgmt', 'NT Service\MSSQLSERVER')
order by sp.[type_desc] collate Latin1_General_BIN asc,
   lower(sp.[name]) collate Latin1_General_BIN asc;
'@
            }
            default {
            # Error Message with location in this module
               [string[]] $msgs = @(
                  "$($MyInvocation.MyCommand.Name): Connection.Type '$($conn.GetType())' not recognized"
                  Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
               )
               [string] $activity = "switch ('$($conn.GetType())')"
               Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity 'switch ($conn.GetType())' -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module File'
            }
         } # switch ($conn.GetType())

         $dataAdapterList.Add($da)

      } # foreach ($conn in $Connection)

   } # Process

   End {

      if ($nConnections -eq 2 -and $allConnectionsAreSameType) {
         [string[]] $matchColumns = 'type_desc', 'lower_name'
         [string[]] $compareColumns = 'is_disabled', 'default_database_name', 'default_language_name', 'is_fixed_role'
         return $dataAdapterList, $sqlStatementLocation, $matchColumns, $compareColumns
      }
      else {
         return $dataAdapterList, $sqlStatementLocation
      }

   } # End

} # function New-DataAdapterForServerLevelUsers


function Compare-ServerLevelUsers {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.DataRow[]])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [ValidateCount(2, 2)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Position = 2, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CommandTimeout = $Script:LongCommandTimeout,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Collections.Generic.List[Data.Common.DbConnection]] $dbConnList = New-Object -TypeName 'Collections.Generic.List[Data.Common.DbConnection]'

   } # Begin

   Process {

      foreach ($conn in $Connection) {
         $dbConnList.Add($conn)
      }

   } # Process

   End {

      [Data.Common.DbDataAdapter[]] $dataAdapters, [Management.Automation.CallStackFrame] $sqlStatementLocation, [string[]] $matchColumns, [string[]] $compareColumns = New-DataAdapterForServerLevelUsers -Connection $dbConnList -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount

      [Collections.Generic.List[object]] $objList = New-Object -TypeName 'Collections.Generic.List[object]'

      Compare-DataFromTwoDataAdapters -DataAdapters $dataAdapters -MatchColumns $matchColumns -CompareColumns $compareColumns -SQLStatementLocation $sqlStatementLocation -CallStackCount $CallStackCount `
         -WhenMatched {
            param([Data.DataRow] $row1, [Data.DataRow] $row2, [int] $same, [int] $diff)
            if ($diff -eq 0) {
               [string] $match = 'Match - Same'
               [string] $comparison = "all ${same} same, none different"
            }
            else {
               [string] $match = 'Match - Diffs'
               [string] $comparison = "${same} same, ${diff} different"
            }
            [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
               'MatchStatus'             = $match
               'Server_1'                = $servers[0]
               'ServerName_1'            = $row1['ServerName']
               'type_desc_1'             = $row1['type_desc']
               'name_1'                  = $row1['name']
               'is_disabled_1'           = $row1['is_disabled']
               'default_database_name_1' = $row1['default_database_name']
               'default_language_name_1' = $row1['default_language_name']
               'is_fixed_role_1'         = $row1['is_fixed_role']
               'type_desc_2'             = $row2['type_desc']
               'name_2'                  = $row2['name']
               'is_disabled_2'           = $row2['is_disabled']
               'default_database_name_2' = $row2['default_database_name']
               'default_language_name_2' = $row2['default_language_name']
               'is_fixed_role_2'         = $row2['is_fixed_role']
               'ServerName_2'            = $row2['ServerName']
               'Server_2'                = $servers[1]
               'Comparison'              = $comparison
            })
            $objList.Add($obj)
         } `
         -WhenNotMatched {
            param([int] $which, [Data.DataRow] $row)
            if ($which -eq 1) {
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'             = 'Extra / Missing'
                  'Server_1'                = $servers[0]
                  'ServerName_1'            = $row1['ServerName']
                  'type_desc_1'             = $row['type_desc']
                  'name_1'                  = $row['name']
                  'is_disabled_1'           = $row['is_disabled']
                  'default_database_name_1' = $row['default_database_name']
                  'default_language_name_1' = $row['default_language_name']
                  'is_fixed_role_1'         = $row['is_fixed_role']
                  'type_desc_2'             = ''
                  'name_2'                  = ''
                  'is_disabled_2'           = ''
                  'default_database_name_2' = ''
                  'default_language_name_2' = ''
                  'is_fixed_role_2'         = ''
                  'ServerName_2'            = ''
                  'Server_2'                = $servers[1]
                  'Comparison'              = ''
               })
            }
            else { # $which -eq 2
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'             = 'Missing / Extra'
                  'Server_1'                = $servers[0]
                  'ServerName_1'            = ''
                  'type_desc_1'             = ''
                  'name_1'                  = ''
                  'is_disabled_1'           = ''
                  'default_database_name_1' = ''
                  'default_language_name_1' = ''
                  'is_fixed_role_1'         = ''
                  'type_desc_2'             = $row['type_desc']
                  'name_2'                  = $row['name']
                  'is_disabled_2'           = $row['is_disabled']
                  'default_database_name_2' = $row['default_database_name']
                  'default_language_name_2' = $row['default_language_name']
                  'is_fixed_role_2'         = $row['is_fixed_role']
                  'ServerName_2'            = $row['ServerName']
                  'Server_2'                = $servers[1]
                  'Comparison'              = ''
               })
            }
            $objList.Add($obj)
         } # -WhenNotMatched

      $dataAdapters | % {
         $_.Dispose()
      }

      return $objList

   } # End

} # function Compare-ServerLevelUsers


<# Server Roles
#>


function New-DataAdapterForServerRoles {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.Common.DbDataAdapter[]], [Management.Automation.CallStackFrame])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Position = 1, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CommandTimeout = $Script:DefaultCommandTimeout,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Collections.Generic.List[Data.Common.DbDataAdapter]] $dataAdapterList = New-Object -TypeName 'Collections.Generic.List[Data.Common.DbDataAdapter]'
      [bool] $first = $true
      [Type] $firstConnType = $null
      [int] $nConnections = 0
      [bool] $allConnectionsAreSameType = $true

   } # Begin

   Process {

      foreach ($conn in $Connection) {
         $nConnections += 1

         if ($first) {
            $firstConnType = $conn.GetType()
            $first = $false
         }
         elseif ($conn.GetType() -ne $firstConnType) {
            $allConnectionsAreSameType = $false
         }

         [Management.Automation.CallStackFrame] $sqlStatementLocation = (gcs)[0]; [Data.Common.DbDataAdapter] $da = switch -Exact ($conn.GetType()) {
            'System.Data.SqlClient.SqlConnection' {
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount -Query @'
select cast(ServerProperty('ServerName') as nvarchar(128)) [ServerName],
   sp1.[type_desc] [role_type_desc],
   lower(sp1.[name]) [lower_role_name],
   sp1.[name] [role_name],
   sp1.[is_disabled] [role_is_disabled],
   sp1.[default_database_name] [role_default_database_name],
   sp1.[default_language_name] [role_default_language_name],
   sp1.[is_fixed_role] [role_is_fixed_role],
   sp2.[type_desc] [owner_type_desc],
   sp2.[name] [owner_name],
   sp2.[is_disabled] [owner_is_disabled],
   sp2.[default_database_name] [owner_default_database_name],
   sp2.[default_language_name] [owner_default_language_name],
   sp2.[is_fixed_role] [owner_is_fixed_role]
from [master].[sys].[server_principals] sp1
left outer join [master].[sys].[server_principals] sp2
on sp2.[principal_id] = sp1.[owning_principal_id]
where sp1.[type] = 'R'
order by sp1.[type_desc] collate Latin1_General_BIN asc,
   lower(sp1.[name]) collate Latin1_General_BIN asc;
'@
#   and sp1.[name] not like N'##MS\_%' escape N'\'
            }
            'System.Data.SQLite.SQLiteConnection' {
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -Query 'select ???;'
            }
            default {
            # Error Message with location in this module
               [string[]] $msgs = @(
                  "$($MyInvocation.MyCommand.Name): Connection.Type '$($conn.GetType())' not recognized"
                  Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
               )
               [string] $activity = "switch ('$($conn.GetType())')"
               Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity 'switch ($conn.GetType())' -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module File'
            }
         } # switch ($conn.GetType())

         $dataAdapterList.Add($da)

      } # foreach ($conn in $Connection)

   } # Process

   End {

      if ($nConnections -eq 2 -and $allConnectionsAreSameType) {
         [string[]] $matchColumns = 'role_type_desc', 'lower_role_name'
         [string[]] $compareColumns = 'role_is_disabled', 'role_default_database_name', 'role_default_language_name', 'role_is_fixed_role', 'owner_is_disabled', 'owner_default_database_name', 'owner_default_language_name', 'owner_is_fixed_role'
         return $dataAdapterList, $sqlStatementLocation, $matchColumns, $compareColumns
      }
      else {
         return $dataAdapterList, $sqlStatementLocation
      }

   } # End

} # function New-DataAdapterForServerRoles


function Compare-ServerRoles {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.DataRow[]])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [ValidateCount(2, 2)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Position = 2, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CommandTimeout = $Script:LongCommandTimeout,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Collections.Generic.List[Data.Common.DbConnection]] $dbConnList = New-Object -TypeName 'Collections.Generic.List[Data.Common.DbConnection]'

   } # Begin

   Process {

      foreach ($conn in $Connection) {
         $dbConnList.Add($conn)
      }

   }

   End {

      [Data.Common.DbDataAdapter[]] $dataAdapters, [Management.Automation.CallStackFrame] $sqlStatementLocation, [string[]] $matchColumns, [string[]] $compareColumns = New-DataAdapterForServerRoles -Connection $dbConnList -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount

      [Collections.Generic.List[object]] $objList = New-Object -TypeName 'Collections.Generic.List[object]'

      Compare-DataFromTwoDataAdapters -DataAdapters $dataAdapters -MatchColumns $matchColumns -CompareColumns $compareColumns -SQLStatementLocation $sqlStatementLocation -CallStackCount $CallStackCount `
         -WhenMatched {
            param([Data.DataRow] $row1, [Data.DataRow] $row2, [int] $same, [int] $diff)
            if ($diff -eq 0) {
               [string] $match = 'Match - Same'
               [string] $comparison = "all ${same} same, none different"
            }
            else {
               [string] $match = 'Match - Diffs'
               [string] $comparison = "${same} same, ${diff} different"
            }
            [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
               'MatchStatus'                    = $match
               'Server_1'                       = $servers[0]
               'ServerName_1'                   = $row1['ServerName']
               'role_type_desc_1'               = $row1['role_type_desc']
               'role_name_1'                    = $row1['role_name']
               'role_is_disabled_1'             = $row1['role_is_disabled']
               'role_default_database_name_1'   = $row1['role_default_database_name']
               'role_default_language_name_1'   = $row1['role_default_language_name']
               'role_is_fixed_role_1'           = $row1['role_is_fixed_role']
               'owner_type_desc_1'              = $row1['owner_type_desc']
               'owner_name_1'                   = $row1['owner_name']
               'owner_is_disabled_1'            = $row1['owner_is_disabled']
               'owner_default_database_name_1'  = $row1['owner_default_database_name']
               'owner_default_language_name_1'  = $row1['owner_default_language_name']
               'owner_is_fixed_role_1'          = $row1['owner_is_fixed_role']
               'role_type_desc_2'               = $row2['role_type_desc']
               'role_name_2'                    = $row2['role_name']
               'role_is_disabled_2'             = $row2['role_is_disabled']
               'role_default_database_name_2'   = $row2['role_default_database_name']
               'role_default_language_name_2'   = $row2['role_default_language_name']
               'role_is_fixed_role_2'           = $row2['role_is_fixed_role']
               'owner_type_desc_2'              = $row2['owner_type_desc']
               'owner_name_2'                   = $row2['owner_name']
               'owner_is_disabled_2'            = $row2['owner_is_disabled']
               'owner_default_database_name_2'  = $row2['owner_default_database_name']
               'owner_default_language_name_2'  = $row2['owner_default_language_name']
               'owner_is_fixed_role_2'          = $row2['owner_is_fixed_role']
               'ServerName_2'                   = $row2['ServerName']
               'Server_2'                       = $servers[1]
               'Comparison'                     = $comparison
            })
            $objList.Add($obj)
         } `
         -WhenNotMatched {
            param([int] $which, [Data.DataRow] $row)
            if ($which -eq 1) {
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                    = 'Extra / Missing'
                  'Server_1'                       = $servers[0]
                  'ServerName_1'                   = $row1['ServerName']
                  'role_type_desc_1'               = $row['role_type_desc']
                  'role_name_1'                    = $row['role_name']
                  'role_is_disabled_1'             = $row['role_is_disabled']
                  'role_default_database_name_1'   = $row['role_default_database_name']
                  'role_default_language_name_1'   = $row['role_default_language_name']
                  'role_is_fixed_role_1'           = $row['role_is_fixed_role']
                  'owner_type_desc_1'              = $row['owner_type_desc']
                  'owner_name_1'                   = $row['owner_name']
                  'owner_is_disabled_1'            = $row['owner_is_disabled']
                  'owner_default_database_name_1'  = $row['owner_default_database_name']
                  'owner_default_language_name_1'  = $row['owner_default_language_name']
                  'owner_is_fixed_role_1'          = $row['owner_is_fixed_role']
                  'role_type_desc_2'               = ''
                  'role_name_2'                    = ''
                  'role_is_disabled_2'             = ''
                  'role_default_database_name_2'   = ''
                  'role_default_language_name_2'   = ''
                  'role_is_fixed_role_2'           = ''
                  'owner_type_desc_2'              = ''
                  'owner_name_2'                   = ''
                  'owner_is_disabled_2'            = ''
                  'owner_default_database_name_2'  = ''
                  'owner_default_language_name_2'  = ''
                  'owner_is_fixed_role_2'          = ''
                  'ServerName_2'                   = ''
                  'Server_2'                       = $servers[1]
                  'Comparison'                     = ''
               })
            }
            else { # $which -eq 2
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                    = 'Missing / Extra'
                  'Server_1'                       = $servers[0]
                  'ServerName_1'                   = ''
                  'role_type_desc_1'               = ''
                  'role_name_1'                    = ''
                  'role_is_disabled_1'             = ''
                  'role_default_database_name_1'   = ''
                  'role_default_language_name_1'   = ''
                  'role_is_fixed_role_1'           = ''
                  'owner_type_desc_1'              = ''
                  'owner_name_1'                   = ''
                  'owner_is_disabled_1'            = ''
                  'owner_default_database_name_1'  = ''
                  'owner_default_language_name_1'  = ''
                  'owner_is_fixed_role_1'          = ''
                  'role_type_desc_2'               = $row['role_type_desc']
                  'role_name_2'                    = $row['role_name']
                  'role_is_disabled_2'             = $row['role_is_disabled']
                  'role_default_database_name_2'   = $row['role_default_database_name']
                  'role_default_language_name_2'   = $row['role_default_language_name']
                  'role_is_fixed_role_2'           = $row['role_is_fixed_role']
                  'owner_type_desc_2'              = $row['owner_type_desc']
                  'owner_name_2'                   = $row['owner_name']
                  'owner_is_disabled_2'            = $row['owner_is_disabled']
                  'owner_default_database_name_2'  = $row['owner_default_database_name']
                  'owner_default_language_name_2'  = $row['owner_default_language_name']
                  'owner_is_fixed_role_2'          = $row['owner_is_fixed_role']
                  'ServerName_2'                   = $row['ServerName']
                  'Server_2'                       = $servers[1]
                  'Comparison'                     = ''
               })
            }
            $objList.Add($obj)
         } # -WhenNotMatched

      $dataAdapters | % {
         $_.Dispose()
      }

      return $objList

   } # End

} # function Compare-ServerRoles


<# Server Role Members
#>


function New-DataAdapterForServerRoleMembers {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.Common.DbDataAdapter[]], [Management.Automation.CallStackFrame])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Position = 1, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CommandTimeout = $Script:DefaultCommandTimeout,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Collections.Generic.List[Data.Common.DbDataAdapter]] $dataAdapterList = New-Object -TypeName 'Collections.Generic.List[Data.Common.DbDataAdapter]'
      [bool] $first = $true
      [Type] $firstConnType = $null
      [int] $nConnections = 0
      [bool] $allConnectionsAreSameType = $true

   } # Begin

   Process {

      foreach ($conn in $Connection) {
         $nConnections += 1

         if ($first) {
            $firstConnType = $conn.GetType()
            $first = $false
         }
         elseif ($conn.GetType() -ne $firstConnType) {
            $allConnectionsAreSameType = $false
         }

         [Management.Automation.CallStackFrame] $sqlStatementLocation = (gcs)[0]; [Data.Common.DbDataAdapter] $da = switch -Exact ($conn.GetType()) {
            'System.Data.SqlClient.SqlConnection' {
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount -Query @'
select cast(ServerProperty('ServerName') as nvarchar(128)) [ServerName],
   sp1.[type_desc] [role_type_desc],
   lower(sp1.[name]) [lower_role_name],
   sp1.[name] [role_name],
   sp1.[is_disabled] [role_is_disabled],
   sp1.[default_database_name] [role_default_database_name],
   sp1.[default_language_name] [role_default_language_name],
   sp1.[is_fixed_role] [role_is_fixed_role],
   sp2.[type_desc] [member_type_desc],
   lower(sp2.[name]) [lower_member_name],
   sp2.[name] [member_name],
   sp2.[is_disabled] [member_is_disabled],
   sp2.[default_database_name] [member_default_database_name],
   sp2.[default_language_name] [member_default_language_name],
   sp2.[is_fixed_role] [member_is_fixed_role]
from [master].[sys].[server_role_members] srm
left outer join [master].[sys].[server_principals] sp1
on sp1.[principal_id] = srm.[role_principal_id]
left outer join [master].[sys].[server_principals] sp2
on sp2.[principal_id] = srm.[member_principal_id]
where sp1.[type] = 'R'
   and sp1.[name] not like N'##MS\_%' escape N'\'
order by sp1.[type_desc] collate Latin1_General_BIN asc,
   lower(sp1.[name]) collate Latin1_General_BIN asc,
   sp2.[type_desc] collate Latin1_General_BIN asc,
   lower(sp2.[name]) collate Latin1_General_BIN asc;
'@
            }
            'System.Data.SQLite.SQLiteConnection' {
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -Query 'select ???;'
            }
            default {
            # Error Message with location in this module
               [string[]] $msgs = @(
                  "$($MyInvocation.MyCommand.Name): Connection.Type '$($conn.GetType())' not recognized"
                  Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
               )
               [string] $activity = "switch ('$($conn.GetType())')"
               Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity 'switch ($conn.GetType())' -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module File'
            }
         } # switch ($conn.GetType())

         $dataAdapterList.Add($da)

      } # foreach ($conn in $Connection)

   } # Process

   End {

      if ($nConnections -eq 2 -and $allConnectionsAreSameType) {
         [string[]] $matchColumns = 'role_type_desc', 'lower_role_name', 'member_type_desc', 'lower_member_name'
         [string[]] $compareColumns = 'role_is_disabled', 'role_default_database_name', 'role_default_language_name', 'role_is_fixed_role', 'member_is_disabled', 'member_default_database_name', 'member_default_language_name', 'member_is_fixed_role'
         return $dataAdapterList, $sqlStatementLocation, $matchColumns, $compareColumns
      }
      else {
         return $dataAdapterList, $sqlStatementLocation
      }

   } # End

} # function New-DataAdapterForServerRoleMembers


function Compare-ServerRoleMembers {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.DataRow[]])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [ValidateCount(2, 2)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Position = 2, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CommandTimeout = $Script:LongCommandTimeout,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Collections.Generic.List[Data.Common.DbConnection]] $dbConnList = New-Object -TypeName 'Collections.Generic.List[Data.Common.DbConnection]'

   } # Begin

   Process {

      foreach ($conn in $Connection) {
         $dbConnList.Add($conn)
      }

   }

   End {

      [Data.Common.DbDataAdapter[]] $dataAdapters, [Management.Automation.CallStackFrame] $sqlStatementLocation, [string[]] $matchColumns, [string[]] $compareColumns = New-DataAdapterForServerRoleMembers -Connection $dbConnList -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount

      [Collections.Generic.List[object]] $objList = New-Object -TypeName 'Collections.Generic.List[object]'

      Compare-DataFromTwoDataAdapters -DataAdapters $dataAdapters -MatchColumns $matchColumns -CompareColumns $compareColumns -SQLStatementLocation $sqlStatementLocation -CallStackCount $CallStackCount `
         -WhenMatched {
            param([Data.DataRow] $row1, [Data.DataRow] $row2, [int] $same, [int] $diff)
            if ($diff -eq 0) {
               [string] $match = 'Match - Same'
               [string] $comparison = "all ${same} same, none different"
            }
            else {
               [string] $match = 'Match - Diffs'
               [string] $comparison = "${same} same, ${diff} different"
            }
            [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
               'MatchStatus'                    = $match
               'Server_1'                       = $servers[0]
               'ServerName_1'                   = $row1['ServerName']
               'role_type_desc_1'               = $row1['role_type_desc']
               'role_name_1'                    = $row1['role_name']
               'role_is_disabled_1'             = $row1['role_is_disabled']
               'role_default_database_name_1'   = $row1['role_default_database_name']
               'role_default_language_name_1'   = $row1['role_default_language_name']
               'role_is_fixed_role_1'           = $row1['role_is_fixed_role']
               'member_type_desc_1'             = $row1['member_type_desc']
               'member_name_1'                  = $row1['member_name']
               'member_is_disabled_1'           = $row1['member_is_disabled']
               'member_default_database_name_1' = $row1['member_default_database_name']
               'member_default_language_name_1' = $row1['member_default_language_name']
               'member_is_fixed_role_1'         = $row1['member_is_fixed_role']
               'role_type_desc_2'               = $row2['role_type_desc']
               'role_name_2'                    = $row2['role_name']
               'role_is_disabled_2'             = $row2['role_is_disabled']
               'role_default_database_name_2'   = $row2['role_default_database_name']
               'role_default_language_name_2'   = $row2['role_default_language_name']
               'role_is_fixed_role_2'           = $row2['role_is_fixed_role']
               'member_type_desc_2'             = $row2['member_type_desc']
               'member_name_2'                  = $row2['member_name']
               'member_is_disabled_2'           = $row2['member_is_disabled']
               'member_default_database_name_2' = $row2['member_default_database_name']
               'member_default_language_name_2' = $row2['member_default_language_name']
               'member_is_fixed_role_2'         = $row2['member_is_fixed_role']
               'ServerName_2'                   = $row2['ServerName']
               'Server_2'                       = $servers[1]
               'Comparison'                     = $comparison
            })
            $objList.Add($obj)
         } `
         -WhenNotMatched {
            param([int] $which, [Data.DataRow] $row)
            if ($which -eq 1) {
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                    = 'Extra / Missing'
                  'Server_1'                       = $servers[0]
                  'ServerName_1'                   = $row1['ServerName']
                  'role_type_desc_1'               = $row['role_type_desc']
                  'role_name_1'                    = $row['role_name']
                  'role_is_disabled_1'             = $row['role_is_disabled']
                  'role_default_database_name_1'   = $row['role_default_database_name']
                  'role_default_language_name_1'   = $row['role_default_language_name']
                  'role_is_fixed_role_1'           = $row['role_is_fixed_role']
                  'member_type_desc_1'             = $row['member_type_desc']
                  'member_name_1'                  = $row['member_name']
                  'member_is_disabled_1'           = $row['member_is_disabled']
                  'member_default_database_name_1' = $row['member_default_database_name']
                  'member_default_language_name_1' = $row['member_default_language_name']
                  'member_is_fixed_role_1'         = $row['member_is_fixed_role']
                  'role_type_desc_2'               = ''
                  'role_name_2'                    = ''
                  'role_is_disabled_2'             = ''
                  'role_default_database_name_2'   = ''
                  'role_default_language_name_2'   = ''
                  'role_is_fixed_role_2'           = ''
                  'member_type_desc_2'             = ''
                  'member_name_2'                  = ''
                  'member_is_disabled_2'           = ''
                  'member_default_database_name_2' = ''
                  'member_default_language_name_2' = ''
                  'member_is_fixed_role_2'         = ''
                  'ServerName_2'                   = ''
                  'Server_2'                       = $servers[1]
                  'Comparison'                     = ''
               })
            }
            else { # $which -eq 2
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                    = 'Missing / Extra'
                  'Server_1'                       = $servers[0]
                  'ServerName_1'                   = ''
                  'role_type_desc_1'               = ''
                  'role_name_1'                    = ''
                  'role_is_disabled_1'             = ''
                  'role_default_database_name_1'   = ''
                  'role_default_language_name_1'   = ''
                  'role_is_fixed_role_1'           = ''
                  'member_type_desc_1'             = ''
                  'member_name_1'                  = ''
                  'member_is_disabled_1'           = ''
                  'member_default_database_name_1' = ''
                  'member_default_language_name_1' = ''
                  'member_is_fixed_role_1'         = ''
                  'role_type_desc_2'               = $row['role_type_desc']
                  'role_name_2'                    = $row['role_name']
                  'role_is_disabled_2'             = $row['role_is_disabled']
                  'role_default_database_name_2'   = $row['role_default_database_name']
                  'role_default_language_name_2'   = $row['role_default_language_name']
                  'role_is_fixed_role_2'           = $row['role_is_fixed_role']
                  'member_type_desc_2'             = $row['member_type_desc']
                  'member_name_2'                  = $row['member_name']
                  'member_is_disabled_2'           = $row['member_is_disabled']
                  'member_default_database_name_2' = $row['member_default_database_name']
                  'member_default_language_name_2' = $row['member_default_language_name']
                  'member_is_fixed_role_2'         = $row['member_is_fixed_role']
                  'ServerName_2'                   = $row['ServerName']
                  'Server_2'                       = $servers[1]
                  'Comparison'                     = ''
               })
            }
            $objList.Add($obj)
         } # -WhenNotMatched

      $dataAdapters | % {
         $_.Dispose()
      }

      return $objList

   } # End

} # function Compare-ServerRoleMembers


<# Server Level Permissions
#>

function New-DataAdapterForServerLevelPermissions {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.Common.DbDataAdapter[]], [Management.Automation.CallStackFrame])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Position = 1, Mandatory = $false, ValueFromPipeline = $false)]
      [string] $User = [NullString]::Value,
      [Parameter(Position = 2, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CommandTimeout = $Script:DefaultCommandTimeout,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Collections.Generic.List[Data.Common.DbDataAdapter]] $dataAdapterList = New-Object -TypeName 'Collections.Generic.List[Data.Common.DbDataAdapter]'
      [bool] $first = $true
      [Type] $firstConnType = $null
      [int] $nConnections = 0
      [bool] $allConnectionsAreSameType = $true

   } # Begin

   Process {

      foreach ($conn in $Connection) {
         $nConnections += 1

         if ($first) {
            $firstConnType = $conn.GetType()
            $first = $false
         }
         elseif ($conn.GetType() -ne $firstConnType) {
            $allConnectionsAreSameType = $false
         }

         [Management.Automation.CallStackFrame] $sqlStatementLocation = (gcs)[0]; [Data.Common.DbDataAdapter] $da = switch -Exact ($conn.GetType()) {
            'System.Data.SqlClient.SqlConnection' {
               if ($null -eq $User) {
                  New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount -Query @'
select cast(ServerProperty(N'ServerName') as nvarchar(128)) [ServerName],
   case
      when db_id() <= 4 then N'S ' + str(db_id(), 1)
      else N'U ' + lower(db_name())
   end [lower_database_type_and_id_or_name],
   db_name() [database_name],
   dp.[class],
   dp.[class_desc],
   concat(str(dp.[class], 2), N' ', dp.[class_desc]) [class_with_desc],
   case
      when dp.[major_id] < 0 then N'SYSTEM SECURABLE'
      when dp.[major_id] > 0 then N'USER SECURABLE'
      else N'DATABASE'
   end [major_type],
   dp.[major_id],
   dp.[minor_id],
   case
      when s.[securable_type] is null and dp.[major_id] < 0
      then N''
      else s.[securable_type]
   end [securable_type],
   case
      when s.[securable_type_desc] is null and dp.[major_id] < 0
      then N'SYSTEM VIEW'
      else s.[securable_type_desc]
   end [securable_type_desc],
   lower(case
      when s.[securable_schema_name] is null and dp.[major_id] < 0
      then object_schema_name(dp.[major_id])
      else s.[securable_schema_name]
   end) [lower_securable_schema_name],
   case
      when s.[securable_schema_name] is null and dp.[major_id] < 0
      then object_schema_name(dp.[major_id])
      else s.[securable_schema_name]
   end [securable_schema_name],
   case
      when s.[major_id] is null and dp.[major_id] < 0 and dp.[class] = 0
      then db_id()
      when s.[major_id] is null and dp.[major_id] < 0
      then dp.[major_id]
      else s.[major_id]
   end [securable_major_id],
   lower(case
      when s.[securable_name] is null and dp.[major_id] < 0
      then object_name(dp.[major_id])
      else s.[securable_name]
   end) [lower_securable_name],
   case
      when s.[securable_name] is null and dp.[major_id] < 0
      then object_name(dp.[major_id])
      else s.[securable_name]
   end [securable_name],
   case
      when s.[minor_id] is null and dp.[major_id] < 0
      then dp.[minor_id]
      else s.[minor_id]
   end [securable_minor_id],
   lower(case
      when s.[column_name] is null and dp.[major_id] < 0
      then N''
      else s.[column_name]
   end) [lower_column_name],
   case
      when s.[column_name] is null and dp.[major_id] < 0
      then N''
      else s.[column_name]
   end [column_name],
   case
      when s.[securable_qualified_name] is null and dp.[major_id] < 0
      then concat(object_schema_name(dp.[major_id]), N'.', object_name(dp.[major_id]))
      else s.[securable_qualified_name]
   end [securable_qualified_name],
   s.[owner_sid],
   s.[owner_principal_id],
   s.[owner_name],
   s.[owner_type],
   s.[owner_type_desc],
   s.[owner_is_fixed_role],
   s.[owner_authentication_type],
   s.[owner_authentication_type_desc],
   dp.[grantee_principal_id],
   dp.[grantor_principal_id],
   dp.[type] [permission_type],
   dp.[permission_name],
   dp.[state],
   dp.[state_desc],
   lower(dpa.[name]) [lower_grantee_name],
   dpa.[name] [grantee_name],
   dpa.[type] [grantee_type],
   dpa.[type_desc] [grantee_type_desc],
   dpa.[is_fixed_role] [grantee_is_fixed_role],
   dpa.[authentication_type] [grantee_authentication_type],
   dpa.[authentication_type_desc] [grantee_authentication_type_desc],
   dpb.[name] [grantor_name],
   dpb.[type] [grantor_type],
   dpb.[type_desc] [grantor_type_desc],
   dpb.[is_fixed_role] [grantor_is_fixed_role],
   dpb.[authentication_type] [grantor_authentication_type],
   dpb.[authentication_type_desc] [grantor_authentication_type_desc]
from [sys].[database_permissions] dp
left outer join (
   select 0 [class],
      N'' [securable_type],
      N'DATABASE' [securable_type_desc],
      N'' [securable_schema_name],
      db_id() [major_id],
      db_name() [securable_name],
      0 [minor_id],
      N'' [column_name],
      db_name() [securable_qualified_name],
      db.[owner_sid] [owner_sid],
      NULL [owner_principal_id],
      sp0.[name] [owner_name],
      sp0.[type] [owner_type],
      sp0.[type_desc] [owner_type_desc],
      sp0.[is_fixed_role] [owner_is_fixed_role],
      NULL [owner_authentication_type],
      NULL [owner_authentication_type_desc]
   from [sys].[databases] db
   left outer join [sys].[server_principals] sp0
   on sp0.[principal_id] = db.[owner_sid]
   where db.[database_id] = db_id()
   union all
   select 1 [class],
      ao1a.[type] [securable_type],
      ao1a.[type_desc] [securable_type_desc],
      object_schema_name(ao1a.[object_id]) [securable_schema_name],
      ao1a.[object_id] [major_id],
      ao1a.[name]  [securable_name],
      0 [minor_id],
      N'' [column_name],
      ao1a.[name] [securable_qualified_name],
      NULL [owner_sid],
      ao1a.[principal_id] [owner_principal_id],
      dp1a.[name] [owner_name],
      dp1a.[type] [owner_type],
      dp1a.[type_desc] [owner_type_desc],
      dp1a.[is_fixed_role] [owner_is_fixed_role],
      dp1a.[authentication_type] [owner_authentication_type],
      dp1a.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[all_objects] ao1a
   left outer join [sys].[database_principals] dp1a
   on dp1a.[principal_id] = ao1a.[principal_id]
   union all
   select 1 [class],
      ao1b.[type] [securable_type],
      ao1b.[type_desc] [securable_type_desc],
      object_schema_name(ao1b.[object_id]) [securable_schema_name],
      ao1b.[object_id] [major_id],
      ao1b.[name] [securable_name],
      ac1b.[column_id] [minor_id],
      ac1b.[name] [column_name],
      concat(object_schema_name(ao1b.[object_id]), N'.', ao1b.[name], N'.', ac1b.[name]) [securable_qualified_name],
      NULL [owner_sid],
      ao1b.[principal_id] [owner_principal_id],
      dp1b.[name] [owner_name],
      dp1b.[type] [owner_type],
      dp1b.[type_desc] [owner_type_desc],
      dp1b.[is_fixed_role] [owner_is_fixed_role],
      dp1b.[authentication_type] [owner_authentication_type],
      dp1b.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[all_objects] ao1b
   inner join [sys].[all_columns] ac1b
   on ac1b.[object_id] = ao1b.[object_id]
   left outer join [sys].[database_principals] dp1b
   on dp1b.[principal_id] = ao1b.[principal_id]
   union all
   select 3 [class],
      N'' [securable_type],
      N'SCHEMA' [securable_type_desc],
      s3.[name] [securable_schema_name],
      s3.[schema_id] [major_id],
      s3.[name] [securable_name],
      0 [minor_id],
      NULL [column_name],
      s3.[name] [securable_qualified_name],
      NULL [owner_sid],
      s3.[principal_id] [owner_principal_id],
      dp3.[name] [owner_name],
      dp3.[type] [owner_type],
      dp3.[type_desc] [owner_type_desc],
      dp3.[is_fixed_role] [owner_is_fixed_role],
      dp3.[authentication_type] [owner_authentication_type],
      dp3.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[schemas] s3
   left outer join [sys].[database_principals] dp3
   on dp3.[principal_id] = s3.[principal_id]
) s
on dp.[class] = 0 and s.[class] = dp.[class]
or exists (
   select dp.[class], dp.[major_id], dp.[minor_id]
   intersect
   select s.[class], s.[major_id], s.[minor_id]
)
left outer join [sys].[database_principals] dpa
on dpa.[principal_id] = dp.[grantee_principal_id]
left outer join [sys].[database_principals] dpb
on dpb.[principal_id] = dp.[grantor_principal_id]
order by case
      when db_id() <= 4 then N'S ' + str(db_id(), 1)
      else N'U ' + lower(db_name())
   end collate Latin1_General_BIN asc,
   dp.[class] asc,
   lower(case
      when s.[securable_type_desc] is null and dp.[major_id] < 0
      then object_schema_name(dp.[major_id])
      else s.[securable_schema_name]
   end) collate Latin1_General_BIN asc,
   lower(case
      when s.[securable_type_desc] is null and dp.[major_id] < 0
      then object_name(dp.[major_id])
      else s.[securable_name]
   end) collate Latin1_General_BIN asc,
   lower(s.[column_name]) collate Latin1_General_BIN asc,
   dpa.[type] collate Latin1_General_BIN asc,
   lower(dpa.[name]) collate Latin1_General_BIN asc,
   dp.[permission_name] collate Latin1_General_BIN asc;
'@
               } # if ($null -eq $User)
               else { # $null -ne $User
                  [Collections.Generic.Dictionary[[string], [ValueTuple[[Data.SqlDbType], [int]]]]] $paramTypeDict = New-Object -TypeName 'Collections.Generic.Dictionary[[string], [ValueTuple[[Data.SqlDbType], [int]]]]'
                  $paramTypeDict.Add('@user', [ValueTuple]::Create([Data.SqlDbType]::NVarChar, 128))
                  New-DataAdapter -Connection $conn -ParameterTypeDictionary $paramTypeDict -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount -Query @'
select cast(ServerProperty(N'ServerName') as nvarchar(128)) [ServerName],
   case
      when db_id() <= 4 then N'S ' + str(db_id(), 1)
      else N'U ' + lower(db_name())
   end [lower_database_type_and_id_or_name],
   db_name() [database_name],
   dp.[class],
   dp.[class_desc],
   concat(str(dp.[class], 2), N' ', dp.[class_desc]) [class_with_desc],
   case
      when dp.[major_id] < 0 then N'SYSTEM SECURABLE'
      when dp.[major_id] > 0 then N'USER SECURABLE'
      else N'DATABASE'
   end [major_type],
   dp.[major_id],
   dp.[minor_id],
   case
      when s.[securable_type] is null and dp.[major_id] < 0
      then N''
      else s.[securable_type]
   end [securable_type],
   case
      when s.[securable_type_desc] is null and dp.[major_id] < 0
      then N'SYSTEM VIEW'
      else s.[securable_type_desc]
   end [securable_type_desc],
   lower(case
      when s.[securable_schema_name] is null and dp.[major_id] < 0
      then object_schema_name(dp.[major_id])
      else s.[securable_schema_name]
   end) [lower_securable_schema_name],
   case
      when s.[securable_schema_name] is null and dp.[major_id] < 0
      then object_schema_name(dp.[major_id])
      else s.[securable_schema_name]
   end [securable_schema_name],
   case
      when s.[major_id] is null and dp.[major_id] < 0 and dp.[class] = 0
      then db_id()
      when s.[major_id] is null and dp.[major_id] < 0
      then dp.[major_id]
      else s.[major_id]
   end [securable_major_id],
   lower(case
      when s.[securable_name] is null and dp.[major_id] < 0
      then object_name(dp.[major_id])
      else s.[securable_name]
   end) [lower_securable_name],
   case
      when s.[securable_name] is null and dp.[major_id] < 0
      then object_name(dp.[major_id])
      else s.[securable_name]
   end [securable_name],
   case
      when s.[minor_id] is null and dp.[major_id] < 0
      then dp.[minor_id]
      else s.[minor_id]
   end [securable_minor_id],
   lower(case
      when s.[column_name] is null and dp.[major_id] < 0
      then N''
      else s.[column_name]
   end) [lower_column_name],
   case
      when s.[column_name] is null and dp.[major_id] < 0
      then N''
      else s.[column_name]
   end [column_name],
   case
      when s.[securable_qualified_name] is null and dp.[major_id] < 0
      then concat(object_schema_name(dp.[major_id]), N'.', object_name(dp.[major_id]))
      else s.[securable_qualified_name]
   end [securable_qualified_name],
   s.[owner_sid],
   s.[owner_principal_id],
   s.[owner_name],
   s.[owner_type],
   s.[owner_type_desc],
   s.[owner_is_fixed_role],
   s.[owner_authentication_type],
   s.[owner_authentication_type_desc],
   dp.[grantee_principal_id],
   dp.[grantor_principal_id],
   dp.[type] [permission_type],
   dp.[permission_name],
   dp.[state],
   dp.[state_desc],
   lower(dpa.[name]) [lower_grantee_name],
   dpa.[name] [grantee_name],
   dpa.[type] [grantee_type],
   dpa.[type_desc] [grantee_type_desc],
   dpa.[is_fixed_role] [grantee_is_fixed_role],
   dpa.[authentication_type] [grantee_authentication_type],
   dpa.[authentication_type_desc] [grantee_authentication_type_desc],
   dpb.[name] [grantor_name],
   dpb.[type] [grantor_type],
   dpb.[type_desc] [grantor_type_desc],
   dpb.[is_fixed_role] [grantor_is_fixed_role],
   dpb.[authentication_type] [grantor_authentication_type],
   dpb.[authentication_type_desc] [grantor_authentication_type_desc]
from [sys].[database_permissions] dp
left outer join (
   select 0 [class],
      N'' [securable_type],
      N'DATABASE' [securable_type_desc],
      N'' [securable_schema_name],
      db_id() [major_id],
      db_name() [securable_name],
      0 [minor_id],
      N'' [column_name],
      db_name() [securable_qualified_name],
      db.[owner_sid] [owner_sid],
      NULL [owner_principal_id],
      sp0.[name] [owner_name],
      sp0.[type] [owner_type],
      sp0.[type_desc] [owner_type_desc],
      sp0.[is_fixed_role] [owner_is_fixed_role],
      NULL [owner_authentication_type],
      NULL [owner_authentication_type_desc]
   from [sys].[databases] db
   left outer join [sys].[server_principals] sp0
   on sp0.[principal_id] = db.[owner_sid]
   where db.[database_id] = db_id()
   union all
   select 1 [class],
      ao1a.[type] [securable_type],
      ao1a.[type_desc] [securable_type_desc],
      object_schema_name(ao1a.[object_id]) [securable_schema_name],
      ao1a.[object_id] [major_id],
      ao1a.[name]  [securable_name],
      0 [minor_id],
      N'' [column_name],
      ao1a.[name] [securable_qualified_name],
      NULL [owner_sid],
      ao1a.[principal_id] [owner_principal_id],
      dp1a.[name] [owner_name],
      dp1a.[type] [owner_type],
      dp1a.[type_desc] [owner_type_desc],
      dp1a.[is_fixed_role] [owner_is_fixed_role],
      dp1a.[authentication_type] [owner_authentication_type],
      dp1a.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[all_objects] ao1a
   left outer join [sys].[database_principals] dp1a
   on dp1a.[principal_id] = ao1a.[principal_id]
   union all
   select 1 [class],
      ao1b.[type] [securable_type],
      ao1b.[type_desc] [securable_type_desc],
      object_schema_name(ao1b.[object_id]) [securable_schema_name],
      ao1b.[object_id] [major_id],
      ao1b.[name] [securable_name],
      ac1b.[column_id] [minor_id],
      ac1b.[name] [column_name],
      concat(object_schema_name(ao1b.[object_id]), N'.', ao1b.[name], N'.', ac1b.[name]) [securable_qualified_name],
      NULL [owner_sid],
      ao1b.[principal_id] [owner_principal_id],
      dp1b.[name] [owner_name],
      dp1b.[type] [owner_type],
      dp1b.[type_desc] [owner_type_desc],
      dp1b.[is_fixed_role] [owner_is_fixed_role],
      dp1b.[authentication_type] [owner_authentication_type],
      dp1b.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[all_objects] ao1b
   inner join [sys].[all_columns] ac1b
   on ac1b.[object_id] = ao1b.[object_id]
   left outer join [sys].[database_principals] dp1b
   on dp1b.[principal_id] = ao1b.[principal_id]
   union all
   select 3 [class],
      N'' [securable_type],
      N'SCHEMA' [securable_type_desc],
      s3.[name] [securable_schema_name],
      s3.[schema_id] [major_id],
      s3.[name] [securable_name],
      0 [minor_id],
      NULL [column_name],
      s3.[name] [securable_qualified_name],
      NULL [owner_sid],
      s3.[principal_id] [owner_principal_id],
      dp3.[name] [owner_name],
      dp3.[type] [owner_type],
      dp3.[type_desc] [owner_type_desc],
      dp3.[is_fixed_role] [owner_is_fixed_role],
      dp3.[authentication_type] [owner_authentication_type],
      dp3.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[schemas] s3
   left outer join [sys].[database_principals] dp3
   on dp3.[principal_id] = s3.[principal_id]
) s
on dp.[class] = 0 and s.[class] = dp.[class]
or exists (
   select dp.[class], dp.[major_id], dp.[minor_id]
   intersect
   select s.[class], s.[major_id], s.[minor_id]
)
left outer join [sys].[database_principals] dpa
on dpa.[principal_id] = dp.[grantee_principal_id]
left outer join [sys].[database_principals] dpb
on dpb.[principal_id] = dp.[grantor_principal_id]
where dpa.[name] = @user
order by case
      when db_id() <= 4 then N'S ' + str(db_id(), 1)
      else N'U ' + lower(db_name())
   end collate Latin1_General_BIN asc,
   dp.[class] asc,
   lower(case
      when s.[securable_type_desc] is null and dp.[major_id] < 0
      then object_schema_name(dp.[major_id])
      else s.[securable_schema_name]
   end) collate Latin1_General_BIN asc,
   lower(case
      when s.[securable_type_desc] is null and dp.[major_id] < 0
      then object_name(dp.[major_id])
      else s.[securable_name]
   end) collate Latin1_General_BIN asc,
   lower(s.[column_name]) collate Latin1_General_BIN asc,
   dp.[permission_name] collate Latin1_General_BIN asc;
'@
               } # else ($null -ne $User)
            } # 'System.Data.SqlClient.SqlConnection'
            'System.Data.SQLite.SQLiteConnection' {
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -Query 'select ???;'
            }
            default {
            # Error Message with location in this module
               [string[]] $msgs = @(
                  "$($MyInvocation.MyCommand.Name): Connection.Type '$($conn.GetType())' not recognized"
                  Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
               )
               [string] $activity = "switch ('$($conn.GetType())')"
               Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity 'switch ($conn.GetType())' -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module File'
            }
         } # switch ($conn.GetType())

         $dataAdapterList.Add($da)

      } # foreach ($conn in $Connection)

   } # Process

   End {

      if ($nConnections -eq 2 -and $allConnectionsAreSameType) {
         [string[]] $matchColumns = 'lower_database_type_and_id_or_name', 'class_with_desc', 'lower_securable_schema_name', 'lower_securable_name', 'lower_column_name', 'grantee_type', 'lower_grantee_name', 'permission_name'
         [string[]] $compareColumns = 'major_type', 'securable_type', 'securable_type_desc', 'securable_qualified_name', 'owner_name', 'owner_type', 'owner_type_desc', 'owner_is_fixed_role', 'owner_authentication_type', 'owner_authentication_type_desc', 'state', 'state_desc', 'grantee_name', 'grantee_type', 'grantee_type_desc', 'grantee_is_fixed_role', 'grantee_authentication_type', 'grantee_authentication_type_desc', 'grantor_name', 'grantor_type', 'grantor_type_desc', 'grantor_is_fixed_role', 'grantor_authentication_type', 'grantor_authentication_type_desc'
         return $dataAdapterList, $sqlStatementLocation, $matchColumns, $compareColumns
      }
      else {
         return $dataAdapterList, $sqlStatementLocation
      }

   } # End

} # function New-DataAdapterForServerLevelPermissions


function Compare-ServerLevelPermissions {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.DataRow[]])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [ValidateCount(2, 2)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Position = 2, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CommandTimeout = $Script:LongCommandTimeout,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Collections.Generic.List[Data.Common.DbConnection]] $dbConnList = New-Object -TypeName 'Collections.Generic.List[Data.Common.DbConnection]'

   } # Begin

   Process {

      foreach ($conn in $Connection) {
         $dbConnList.Add($conn)
      }

   }

   End {

      [Data.Common.DbDataAdapter[]] $dataAdapters, [Management.Automation.CallStackFrame] $sqlStatementLocation, [string[]] $matchColumns, [string[]] $compareColumns = New-DataAdapterForServerLevelPermissions -Connection $dbConnList -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount

      [Collections.Generic.List[object]] $objList = New-Object -TypeName 'Collections.Generic.List[object]'

      Compare-DataFromTwoDataAdapters -DataAdapters $dataAdapters -MatchColumns $matchColumns -CompareColumns $compareColumns -SQLStatementLocation $sqlStatementLocation -CallStackCount $CallStackCount `
         -WhenMatched {
            param([Data.DataRow] $row1, [Data.DataRow] $row2, [int] $same, [int] $diff)
            if ($diff -eq 0) {
               [string] $match = 'Match - Same'
               [string] $comparison = "all ${same} same, none different"
            }
            else {
               [string] $match = 'Match - Diffs'
               [string] $comparison = "${same} same, ${diff} different"
            }
            [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
               'MatchStatus'                        = $match
               'Server_1'                           = $servers[0]
               'ServerName_1'                       = $row1['ServerName']
               'database_name_1'                    = $row1['database_name']
               'class_1'                            = $row1['class']
               'class_desc_1'                       = $row1['class_desc']
               'major_type_1'                       = $row1['major_type']
               'major_id_1'                         = $row1['major_id']
               'minor_id_1'                         = $row1['minor_id']
               'securable_type_1'                   = $row1['securable_type']
               'securable_type_desc_1'              = $row1['securable_type_desc']
               'securable_schema_name_1'            = $row1['securable_schema_name']
               'securable_major_id_1'               = $row1['securable_major_id']
               'securable_name_1'                   = $row1['securable_name']
               'securable_minor_id_1'               = $row1['securable_minor_id']
               'column_name_1'                      = $row1['column_name']
               'securable_qualified_name_1'         = $row1['securable_qualified_name']
               'owner_name_1'                       = $row1['owner_name']
               'owner_type_1'                       = $row1['owner_type']
               'owner_type_desc_1'                  = $row1['owner_type_desc']
               'owner_is_fixed_role_1'              = $row1['owner_is_fixed_role']
               'owner_authentication_type_1'        = $row1['owner_authentication_type']
               'owner_authentication_type_desc_1'   = $row1['owner_authentication_type_desc']
               'grantee_principal_id_1'             = $row1['grantee_principal_id']
               'grantor_principal_id_1'             = $row1['grantor_principal_id']
               'permission_type_1'                  = $row1['permission_type']
               'permission_name_1'                  = $row1['permission_name']
               'state_1'                            = $row1['state']
               'state_desc_1'                       = $row1['state_desc']
               'grantee_name_1'                     = $row1['grantee_name']
               'grantee_type_1'                     = $row1['grantee_type']
               'grantee_type_desc_1'                = $row1['grantee_type_desc']
               'grantee_is_fixed_role_1'            = $row1['grantee_is_fixed_role']
               'grantee_authentication_type_1'      = $row1['grantee_authentication_type']
               'grantee_authentication_type_desc_1' = $row1['grantee_authentication_type_desc']
               'grantor_name_1'                     = $row1['grantor_name']
               'grantor_type_1'                     = $row1['grantor_type']
               'grantor_type_desc_1'                = $row1['grantor_type_desc']
               'grantor_is_fixed_role_1'            = $row1['grantor_is_fixed_role']
               'grantor_authentication_type_1'      = $row1['grantor_authentication_type']
               'grantor_authentication_type_desc_1' = $row1['grantor_authentication_type_desc']
               'database_name_2'                    = $row2['database_name']
               'class_2'                            = $row2['class']
               'class_desc_2'                       = $row2['class_desc']
               'major_type_2'                       = $row2['major_type']
               'major_id_2'                         = $row2['major_id']
               'minor_id_2'                         = $row2['minor_id']
               'securable_type_2'                   = $row2['securable_type']
               'securable_type_desc_2'              = $row2['securable_type_desc']
               'securable_schema_name_2'            = $row2['securable_schema_name']
               'securable_major_id_2'               = $row2['securable_major_id']
               'securable_name_2'                   = $row2['securable_name']
               'securable_minor_id_2'               = $row2['securable_minor_id']
               'column_name_2'                      = $row2['column_name']
               'securable_qualified_name_2'         = $row2['securable_qualified_name']
               'owner_name_2'                       = $row2['owner_name']
               'owner_type_2'                       = $row2['owner_type']
               'owner_type_desc_2'                  = $row2['owner_type_desc']
               'owner_is_fixed_role_2'              = $row2['owner_is_fixed_role']
               'owner_authentication_type_2'        = $row2['owner_authentication_type']
               'owner_authentication_type_desc_2'   = $row2['owner_authentication_type_desc']
               'grantee_principal_id_2'             = $row2['grantee_principal_id']
               'grantor_principal_id_2'             = $row2['grantor_principal_id']
               'permission_type_2'                  = $row2['permission_type']
               'permission_name_2'                  = $row2['permission_name']
               'state_2'                            = $row2['state']
               'state_desc_2'                       = $row2['state_desc']
               'grantee_name_2'                     = $row2['grantee_name']
               'grantee_type_2'                     = $row2['grantee_type']
               'grantee_type_desc_2'                = $row2['grantee_type_desc']
               'grantee_is_fixed_role_2'            = $row2['grantee_is_fixed_role']
               'grantee_authentication_type_2'      = $row2['grantee_authentication_type']
               'grantee_authentication_type_desc_2' = $row2['grantee_authentication_type_desc']
               'grantor_name_2'                     = $row2['grantor_name']
               'grantor_type_2'                     = $row2['grantor_type']
               'grantor_type_desc_2'                = $row2['grantor_type_desc']
               'grantor_is_fixed_role_2'            = $row2['grantor_is_fixed_role']
               'grantor_authentication_type_2'      = $row2['grantor_authentication_type']
               'grantor_authentication_type_desc_2' = $row2['grantor_authentication_type_desc']
               'ServerName_2'                       = $row2['ServerName']
               'Server_2'                           = $servers[1]
               'Comparison'                         = $comparison
            })
            $objList.Add($obj)
         } `
         -WhenNotMatched {
            param([int] $which, [Data.DataRow] $row)
            if ($which -eq 1) {
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                        = 'Extra / Missing'
                  'Server_1'                           = $servers[0]
                  'ServerName_1'                       = $row['ServerName']
                  'database_name_1'                    = $row['database_name']
                  'class_1'                            = $row['class']
                  'class_desc_1'                       = $row['class_desc']
                  'major_type_1'                       = $row['major_type']
                  'major_id_1'                         = $row['major_id']
                  'minor_id_1'                         = $row['minor_id']
                  'securable_type_1'                   = $row['securable_type']
                  'securable_type_desc_1'              = $row['securable_type_desc']
                  'securable_schema_name_1'            = $row['securable_schema_name']
                  'securable_major_id_1'               = $row['securable_major_id']
                  'securable_name_1'                   = $row['securable_name']
                  'securable_minor_id_1'               = $row['securable_minor_id']
                  'column_name_1'                      = $row['column_name']
                  'securable_qualified_name_1'         = $row['securable_qualified_name']
                  'owner_name_1'                       = $row['owner_name']
                  'owner_type_1'                       = $row['owner_type']
                  'owner_type_desc_1'                  = $row['owner_type_desc']
                  'owner_is_fixed_role_1'              = $row['owner_is_fixed_role']
                  'owner_authentication_type_1'        = $row['owner_authentication_type']
                  'owner_authentication_type_desc_1'   = $row['owner_authentication_type_desc']
                  'grantee_principal_id_1'             = $row['grantee_principal_id']
                  'grantor_principal_id_1'             = $row['grantor_principal_id']
                  'permission_type_1'                  = $row['permission_type']
                  'permission_name_1'                  = $row['permission_name']
                  'state_1'                            = $row['state']
                  'state_desc_1'                       = $row['state_desc']
                  'grantee_name_1'                     = $row['grantee_name']
                  'grantee_type_1'                     = $row['grantee_type']
                  'grantee_type_desc_1'                = $row['grantee_type_desc']
                  'grantee_is_fixed_role_1'            = $row['grantee_is_fixed_role']
                  'grantee_authentication_type_1'      = $row['grantee_authentication_type']
                  'grantee_authentication_type_desc_1' = $row['grantee_authentication_type_desc']
                  'grantor_name_1'                     = $row['grantor_name']
                  'grantor_type_1'                     = $row['grantor_type']
                  'grantor_type_desc_1'                = $row['grantor_type_desc']
                  'grantor_is_fixed_role_1'            = $row['grantor_is_fixed_role']
                  'grantor_authentication_type_1'      = $row['grantor_authentication_type']
                  'grantor_authentication_type_desc_1' = $row['grantor_authentication_type_desc']
                  'database_name_2'                    = ''
                  'class_2'                            = ''
                  'class_desc_2'                       = ''
                  'major_type_2'                       = ''
                  'major_id_2'                         = ''
                  'minor_id_2'                         = ''
                  'securable_type_2'                   = ''
                  'securable_type_desc_2'              = ''
                  'securable_schema_name_2'            = ''
                  'securable_major_id_2'               = ''
                  'securable_name_2'                   = ''
                  'securable_minor_id_2'               = ''
                  'column_name_2'                      = ''
                  'securable_qualified_name_2'         = ''
                  'owner_name_2'                       = ''
                  'owner_type_2'                       = ''
                  'owner_type_desc_2'                  = ''
                  'owner_is_fixed_role_2'              = ''
                  'owner_authentication_type_2'        = ''
                  'owner_authentication_type_desc_2'   = ''
                  'grantee_principal_id_2'             = ''
                  'grantor_principal_id_2'             = ''
                  'permission_type_2'                  = ''
                  'permission_name_2'                  = ''
                  'state_2'                            = ''
                  'state_desc_2'                       = ''
                  'grantee_name_2'                     = ''
                  'grantee_type_2'                     = ''
                  'grantee_type_desc_2'                = ''
                  'grantee_is_fixed_role_2'            = ''
                  'grantee_authentication_type_2'      = ''
                  'grantee_authentication_type_desc_2' = ''
                  'grantor_name_2'                     = ''
                  'grantor_type_2'                     = ''
                  'grantor_type_desc_2'                = ''
                  'grantor_is_fixed_role_2'            = ''
                  'grantor_authentication_type_2'      = ''
                  'grantor_authentication_type_desc_2' = ''
                  'ServerName_2'                       = ''
                  'Server_2'                           = $servers[1]
                  'Comparison'                         = ''
               })
            }
            else { # $which -eq 2
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                        = 'Missing / Extra'
                  'Server_1'                           = $servers[0]
                  'ServerName_1'                       = ''
                  'database_name_1'                    = ''
                  'class_1'                            = ''
                  'class_desc_1'                       = ''
                  'major_type_1'                       = ''
                  'major_id_1'                         = ''
                  'minor_id_1'                         = ''
                  'securable_type_1'                   = ''
                  'securable_type_desc_1'              = ''
                  'securable_schema_name_1'            = ''
                  'securable_major_id_1'               = ''
                  'securable_name_1'                   = ''
                  'securable_minor_id_1'               = ''
                  'column_name_1'                      = ''
                  'securable_qualified_name_1'         = ''
                  'owner_name_1'                       = ''
                  'owner_type_1'                       = ''
                  'owner_type_desc_1'                  = ''
                  'owner_is_fixed_role_1'              = ''
                  'owner_authentication_type_1'        = ''
                  'owner_authentication_type_desc_1'   = ''
                  'grantee_principal_id_1'             = ''
                  'grantor_principal_id_1'             = ''
                  'permission_type_1'                  = ''
                  'permission_name_1'                  = ''
                  'state_1'                            = ''
                  'state_desc_1'                       = ''
                  'grantee_name_1'                     = ''
                  'grantee_type_1'                     = ''
                  'grantee_type_desc_1'                = ''
                  'grantee_is_fixed_role_1'            = ''
                  'grantee_authentication_type_1'      = ''
                  'grantee_authentication_type_desc_1' = ''
                  'grantor_name_1'                     = ''
                  'grantor_type_1'                     = ''
                  'grantor_type_desc_1'                = ''
                  'grantor_is_fixed_role_1'            = ''
                  'grantor_authentication_type_1'      = ''
                  'grantor_authentication_type_desc_1' = ''
                  'database_name_2'                    = $row['database_name']
                  'class_2'                            = $row['class']
                  'class_desc_2'                       = $row['class_desc']
                  'major_type_2'                       = $row['major_type']
                  'major_id_2'                         = $row['major_id']
                  'minor_id_2'                         = $row['minor_id']
                  'securable_type_2'                   = $row['securable_type']
                  'securable_type_desc_2'              = $row['securable_type_desc']
                  'securable_schema_name_2'            = $row['securable_schema_name']
                  'securable_major_id_2'               = $row['securable_major_id']
                  'securable_name_2'                   = $row['securable_name']
                  'securable_minor_id_2'               = $row['securable_minor_id']
                  'column_name_2'                      = $row['column_name']
                  'securable_qualified_name_2'         = $row['securable_qualified_name']
                  'owner_name_2'                       = $row['owner_name']
                  'owner_type_2'                       = $row['owner_type']
                  'owner_type_desc_2'                  = $row['owner_type_desc']
                  'owner_is_fixed_role_2'              = $row['owner_is_fixed_role']
                  'owner_authentication_type_2'        = $row['owner_authentication_type']
                  'owner_authentication_type_desc_2'   = $row['owner_authentication_type_desc']
                  'grantee_principal_id_2'             = $row['grantee_principal_id']
                  'grantor_principal_id_2'             = $row['grantor_principal_id']
                  'permission_type_2'                  = $row['permission_type']
                  'permission_name_2'                  = $row['permission_name']
                  'state_2'                            = $row['state']
                  'state_desc_2'                       = $row['state_desc']
                  'grantee_name_2'                     = $row['grantee_name']
                  'grantee_type_2'                     = $row['grantee_type']
                  'grantee_type_desc_2'                = $row['grantee_type_desc']
                  'grantee_is_fixed_role_2'            = $row['grantee_is_fixed_role']
                  'grantee_authentication_type_2'      = $row['grantee_authentication_type']
                  'grantee_authentication_type_desc_2' = $row['grantee_authentication_type_desc']
                  'grantor_name_2'                     = $row['grantor_name']
                  'grantor_type_2'                     = $row['grantor_type']
                  'grantor_type_desc_2'                = $row['grantor_type_desc']
                  'grantor_is_fixed_role_2'            = $row['grantor_is_fixed_role']
                  'grantor_authentication_type_2'      = $row['grantor_authentication_type']
                  'grantor_authentication_type_desc_2' = $row['grantor_authentication_type_desc']
                  'ServerName_2'                       = $row['ServerName']
                  'Server_2'                           = $servers[1]
                  'Comparison'                         = ''
               })
            }
            $objList.Add($obj)
         } # -WhenNotMatched

      $dataAdapters | % {
         $_.Dispose()
      }

      return $objList

   } # End

} # function Compare-ServerLevelPermissions


<# Database Settings - all databases in one query
#>


function New-DataAdapterForDatabaseSettings {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.Common.DbDataAdapter[]], [Management.Automation.CallStackFrame])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Position = 1, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CommandTimeout = $Script:DefaultCommandTimeout,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Collections.Generic.List[Data.Common.DbDataAdapter]] $dataAdapterList = New-Object -TypeName 'Collections.Generic.List[Data.Common.DbDataAdapter]'
      [bool] $first = $true
      [Type] $firstConnType = $null
      [int] $nConnections = 0
      [bool] $allConnectionsAreSameType = $true

   }

   Process {

      foreach ($conn in $Connection) {
         $nConnections += 1

         if ($first) {
            $firstConnType = $conn.GetType()
            $first = $false
         }
         elseif ($conn.GetType() -ne $firstConnType) {
            $allConnectionsAreSameType = $false
         }

         [Management.Automation.CallStackFrame] $sqlStatementLocation = (gcs)[0]; [Data.Common.DbDataAdapter] $da = switch -Exact ($conn.GetType()) {
            'System.Data.SqlClient.SqlConnection' {
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount -Query @'
select cast(ServerProperty('ServerName') as nvarchar(128)) [ServerName],
   lower(sdb.[name]) [lower_database_name],
   sdb.[name] [database_name],
   convert(nvarchar(100), sdb.[owner_sid], 1) [owner_sid],
   sdb.[compatibility_level],
   sdb.[collation_name],
   sdb.[user_access_desc],
   sdb.[is_read_committed_snapshot_on],
   sdb.[recovery_model_desc],
   sdb.[is_trustworthy_on],
   sdb.[is_query_store_on],
   sdb.[containment_desc],
   sp.[name] [owner_name],
   sp.[type_desc] [owner_type_desc]
from [sys].[databases] sdb
inner join [sys].[server_principals] sp
on sp.[sid] = sdb.[owner_sid]
order by lower(sdb.[name]) collate Latin1_General_BIN asc;
'@
            }
            'System.Data.SQLite.SQLiteConnection' {
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -Query 'select ???;'
            }
            default {
            # Error Message with location in this module
               [string[]] $msgs = @(
                  "$($MyInvocation.MyCommand.Name): Connection.Type '$($conn.GetType())' not recognized"
                  Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
               )
               [string] $activity = "switch ('$($conn.GetType())')"
               Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity 'switch ($conn.GetType())' -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module File'
            }
         } # switch ($conn.GetType())

         $dataAdapterList.Add($da)

      } # % $Connection

   } # Process

   End {

      if ($nConnections -eq 2 -and $allConnectionsAreSameType) {
         [string[]] $matchColumns = , 'lower_database_name'
         [string[]] $compareColumns = 'collation_name', 'user_access_desc', 'is_read_committed_snapshot_on', 'recovery_model_desc', 'is_trustworthy_on', 'is_query_store_on', 'containment_desc', 'owner_name', 'owner_type_desc'
         return $dataAdapterList, $sqlStatementLocation, $matchColumns, $compareColumns
      }
      else {
         return $dataAdapterList, $sqlStatementLocation
      }

   } # End

} # function New-DataAdapterForDatabaseSettings


function Compare-DatabaseSettings {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.DataRow[]])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [ValidateCount(2, 2)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Position = 2, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CommandTimeout = $Script:LongCommandTimeout,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Collections.Generic.List[Data.Common.DbConnection]] $dbConnList = New-Object -TypeName 'Collections.Generic.List[Data.Common.DbConnection]'

   } # Begin

   Process {

      foreach ($conn in $Connection) {
         $dbConnList.Add($conn)
      }

   } # Process

   End {

      [Data.Common.DbDataAdapter[]] $dataAdapters, [Management.Automation.CallStackFrame] $sqlStatementLocation, [string[]] $matchColumns, [string[]] $compareColumns = New-DataAdapterForDatabaseSettings -Connection $dbConnList -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount

      [Collections.Generic.List[object]] $objList = New-Object -TypeName 'Collections.Generic.List[object]'

      Compare-DataFromTwoDataAdapters -DataAdapters $dataAdapters -MatchColumns $matchColumns -CompareColumns $compareColumns -SQLStatementLocation $sqlStatementLocation -CallStackCount $CallStackCount `
         -WhenMatched {
            param([Data.DataRow] $row1, [Data.DataRow] $row2, [int] $same, [int] $diff)
            if ($diff -eq 0) {
               [string] $match = 'Match - Same'
               [string] $comparison = "all ${same} same, none different"
            }
            else {
               [string] $match = 'Match - Diffs'
               [string] $comparison = "${same} same, ${diff} different"
            }

            [Collections.Generic.List[string][]] $remarksLists = (New-Object -TypeName 'Collections.Generic.List[string]'), (New-Object -TypeName 'Collections.Generic.List[string]')
            [int] $i = 0
            foreach ($row in $row1, $row2) {
               [int] $majorVersion = ([version] $dataAdapters[$i].SelectCommand.Connection.ServerVersion).Major

               [int] $expectedCompatibilityLevel = $majorVersion * 10
               if ($row['compatibility_level'] -ne $expectedCompatibilityLevel) {
                  $remarksLists[$i].Add("compatibility_level $($row['compatibility_level']) < ${expectedCompatibilityLevel} for Major Version ${majorVersion}")
               }

               if ($majorVersion -ge 15 -and -not $row['collation_name'].EndsWith('_UTF8')) {
                  $remarksLists[$i].Add("SQL Server 2019 and later databases can use UTF-8 collations such as 'Latin1_General_100_CI_AS_SC_UTF8' rather than $($row['collation_name'])")
               }

               $i += 1
            } # foreach ($row in $row1, $row2) 

            [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
               'MatchStatus'                     = $match
               'Server_1'                        = $servers[0]
               'ServerName_1'                    = $row1['ServerName']
               'database_name_1'                 = $row1['database_name']
               'owner_sid_1'                     = $row1['owner_sid']
               'compatibility_level_1'           = $row1['compatibility_level']
               'collation_name_1'                = $row1['collation_name']
               'user_access_desc_1'              = $row1['user_access_desc']
               'is_read_committed_snapshot_on_1' = $row1['is_read_committed_snapshot_on']
               'recovery_model_desc_1'           = $row1['recovery_model_desc']
               'is_trustworthy_on_1'             = $row1['is_trustworthy_on']
               'is_query_store_on_1'             = $row1['is_query_store_on']
               'containment_desc_1'              = $row1['containment_desc']
               'owner_name_1'                    = $row1['owner_name']
               'owner_type_desc_1'               = $row1['owner_type_desc']
               'Remarks_1'                       = $remarksLists[0] -join ', '
               'database_name_2'                 = $row2['database_name']
               'owner_sid_2'                     = $row2['owner_sid']
               'compatibility_level_2'           = $row2['compatibility_level']
               'collation_name_2'                = $row2['collation_name']
               'user_access_desc_2'              = $row2['user_access_desc']
               'is_read_committed_snapshot_on_2' = $row2['is_read_committed_snapshot_on']
               'recovery_model_desc_2'           = $row2['recovery_model_desc']
               'is_trustworthy_on_2'             = $row2['is_trustworthy_on']
               'is_query_store_on_2'             = $row2['is_query_store_on']
               'containment_desc_2'              = $row2['containment_desc']
               'owner_name_2'                    = $row2['owner_name']
               'owner_type_desc_2'               = $row2['owner_type_desc']
               'Remarks_2'                       = $remarksLists[1] -join ', '
               'ServerName_2'                    = $row2['ServerName']
               'Server_2'                        = $servers[1]
               'Comparison'                      = $comparison
            })
            $objList.Add($obj)
         } `
         -WhenNotMatched {
            param([int] $which, [Data.DataRow] $row)

            [Collections.Generic.List[string]] $remarksList = New-Object -TypeName 'Collections.Generic.List[string]'
            [int] $majorVersion = ([version] $dataAdapters[$which - 1].SelectCommand.Connection.ServerVersion).Major

            [int] $expectedCompatibilityLevel = $majorVersion * 10
            if ($row['compatibility_level'] -ne $expectedCompatibilityLevel) {
               $remarksList.Add("compatibility_level $($row['compatibility_level']) < ${expectedCompatibilityLevel} for Major Version ${majorVersion}")
            }

            if ($majorVersion -ge 15 -and -not $row['collation_name'].EndsWith('_UTF8')) {
               $remarksList.Add("SQL Server 2019 and later databases can use UTF-8 collations such as 'Latin1_General_100_CI_AS_SC_UTF8' rather than $($row['collation_name'])")
            }

            if ($which -eq 1) {
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                     = 'Extra / Missing'
                  'Server_1'                        = $servers[0]
                  'ServerName_1'                    = $row['ServerName']
                  'database_name_1'                 = $row['database_name']
                  'owner_sid_1'                     = $row['owner_sid']
                  'compatibility_level_1'           = $row['compatibility_level']
                  'collation_name_1'                = $row['collation_name']
                  'user_access_desc_1'              = $row['user_access_desc']
                  'is_read_committed_snapshot_on_1' = $row['is_read_committed_snapshot_on']
                  'recovery_model_desc_1'           = $row['recovery_model_desc']
                  'is_trustworthy_on_1'             = $row['is_trustworthy_on']
                  'is_query_store_on_1'             = $row['is_query_store_on']
                  'containment_desc_1'              = $row['containment_desc']
                  'owner_name_1'                    = $row['owner_name']
                  'owner_type_desc_1'               = $row['owner_type_desc']
                  'Remarks_1'                       = $remarksList -join ', '
                  'database_name_2'                 = ''
                  'owner_sid_2'                     = ''
                  'compatibility_level_2'           = ''
                  'collation_name_2'                = ''
                  'user_access_desc_2'              = ''
                  'is_read_committed_snapshot_on_2' = ''
                  'recovery_model_desc_2'           = ''
                  'is_trustworthy_on_2'             = ''
                  'is_query_store_on_2'             = ''
                  'containment_desc_2'              = ''
                  'owner_name_2'                    = ''
                  'owner_type_desc_2'               = ''
                  'Remarks_2'                       = ''
                  'ServerName_2'                    = ''
                  'Server_2'                        = $servers[1]
                  'Comparison'                      = ''
               })
            }
            else { # $which -eq 2
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                     = 'Missing / Extra'
                  'Server_1'                        = $servers[0]
                  'ServerName_1'                    = ''
                  'database_name_1'                 = ''
                  'owner_sid_1'                     = ''
                  'compatibility_level_1'           = ''
                  'collation_name_1'                = ''
                  'user_access_desc_1'              = ''
                  'is_read_committed_snapshot_on_1' = ''
                  'recovery_model_desc_1'           = ''
                  'is_trustworthy_on_1'             = ''
                  'is_query_store_on_1'             = ''
                  'containment_desc_1'              = ''
                  'owner_name_1'                    = ''
                  'owner_type_desc_1'               = ''
                  'Remarks_1'                       = ''
                  'database_name_2'                 = $row['database_name']
                  'owner_sid_2'                     = $row['owner_sid']
                  'compatibility_level_2'           = $row['compatibility_level']
                  'collation_name_2'                = $row['collation_name']
                  'user_access_desc_2'              = $row['user_access_desc']
                  'is_read_committed_snapshot_on_2' = $row['is_read_committed_snapshot_on']
                  'recovery_model_desc_2'           = $row['recovery_model_desc']
                  'is_trustworthy_on_2'             = $row['is_trustworthy_on']
                  'is_query_store_on_2'             = $row['is_query_store_on']
                  'containment_desc_2'              = $row['containment_desc']
                  'owner_name_2'                    = $row['owner_name']
                  'owner_type_desc_2'               = $row['owner_type_desc']
                  'Remarks_2'                       = $remarksList -join ', '
                  'ServerName_2'                    = $row['ServerName']
                  'Server_2'                        = $servers[1]
                  'Comparison'                      = ''
               })
            }
            $objList.Add($obj)
         } # -WhenNotMatched

      $dataAdapters | % {
         $_.Dispose()
      }

      return $objList

   } # End

} # function Compare-DatabaseSettings
