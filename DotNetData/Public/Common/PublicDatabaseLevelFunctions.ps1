<# DotNetData/Public/Common/PublicDatabaseLevelFunctions.ps1
#>


[int] $Script:DefaultCommandTimeout = 30
[int] $Script:LongCommandTimeout = 600


<# Database Users
#>

function New-DataAdapterForDatabaseUsers {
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
   case
      when db_id() <= 4 then N'S ' + str(db_id(), 1)
      else N'U ' + lower(db_name())
   end [lower_database_type_and_id_or_name],
   db_name() [database_name],
   lower(dp.[name]) [lower_database_principal_name],
   dp.[name] [database_principal_name],
   dp.[type_desc] [database_principal_type_desc],
   dp.[default_schema_name],
   dp.[is_fixed_role] [database_principal_is_fixed_role],
   dp.[authentication_type_desc],
   dp.[default_language_name] [database_principal_default_language_name],
   dp.[default_language_lcid],
   dp.[allow_encrypted_value_modifications],
   sp.[name] [server_principal_name],
   sp.[type_desc] [server_principal_type_desc],
   sp.[is_disabled],
   sp.[default_database_name],
   sp.[default_language_name] [server_principal_default_language_name],
   sp.[is_fixed_role] [server_principal_is_fixed_role],
   case
      when sp.[sid] is null
      then N'Missing Login'
      when dp.[type] = 'S' and dp.[principal_id] > 4 and dp.[authentication_type] = 1 and dp.[name] not like N'##MS\_%' escape N'\' and dp.[sid] != sp.[sid]
      then N'SID does not match'
      else N''
   end [orphan]
from [sys].[database_principals] dp
left outer join [sys].[server_principals] sp
on sp.[sid] = dp.[sid]
   or sp.[name] = dp.[name]
where dp.[type] != 'R'
order by case
      when db_id() <= 4 then N'S ' + str(db_id(), 1)
      else N'U ' + lower(db_name())
   end collate Latin1_General_BIN asc,
   lower(dp.[name]) collate Latin1_General_BIN asc;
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
         [string[]] $matchColumns = 'lower_database_type_and_id_or_name', 'lower_database_principal_name'
         [string[]] $compareColumns = 'database_principal_type_desc', 'default_schema_name', 'database_principal_is_fixed_role', 'authentication_type_desc', 'database_principal_default_language_name', 'default_language_lcid', 'allow_encrypted_value_modifications', 'server_principal_name', 'server_principal_type_desc', 'is_disabled', 'default_database_name', 'server_principal_default_language_name', 'server_principal_is_fixed_role', 'orphan'
         return $dataAdapterList, $sqlStatementLocation, $matchColumns, $compareColumns
      }
      else {
         return $dataAdapterList, $sqlStatementLocation
      }

   } # End

} # function New-DataAdapterForDatabaseUsers


function Compare-DatabaseUsers {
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

      [Data.Common.DbDataAdapter[]] $dataAdapters, [Management.Automation.CallStackFrame] $sqlStatementLocation, [string[]] $matchColumns, [string[]] $compareColumns = New-DataAdapterForDatabaseUsers -Connection $dbConnList -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount

      [Collections.Generic.List[object]] $objList = New-Object -TypeName 'Collections.Generic.List[object]'

      [string] $prevDatabaseName = [NullString]::Value
      Compare-DataFromTwoDataAdapters -ForEachDatabase -DataAdapters $dataAdapters -MatchColumns $matchColumns -CompareColumns $compareColumns -SQLStatementLocation $sqlStatementLocation -CallStackCount $CallStackCount `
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
            if ($row2['orphan'] -eq 'SID does not match') {
               [string] $alterSQL2 = "USE [$($row2['database_name'])]; ALTER USER [$($row2['database_principal_name'])] WITH LOGIN = [$($row2['server_principal_name'])];"
            }
            else {
               [string] $alterSQL2 = ''
            }
            [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
               'MatchStatus'                                = $match
               'Server_1'                                   = $servers[0]
               'ServerName_1'                               = $row1['ServerName']
               'database_name_1'                            = $row1['database_name']
               'database_principal_name_1'                  = $row1['database_principal_name']
               'database_principal_type_desc_1'             = $row1['database_principal_type_desc']
               'default_schema_name_1'                      = $row1['default_schema_name']
               'database_principal_is_fixed_role_1'         = $row1['database_principal_is_fixed_role']
               'authentication_type_desc_1'                 = $row1['authentication_type_desc']
               'database_principal_default_language_name_1' = $row1['database_principal_default_language_name']
               'default_language_lcid_1'                    = $row1['default_language_lcid']
               'allow_encrypted_value_modifications_1'      = $row1['allow_encrypted_value_modifications']
               'server_principal_name_1'                    = $row1['server_principal_name']
               'server_principal_type_desc_1'               = $row1['server_principal_type_desc']
               'is_disabled_1'                              = $row1['is_disabled']
               'default_database_name_1'                    = $row1['default_database_name']
               'server_principal_default_language_name_1'   = $row1['server_principal_default_language_name']
               'server_principal_is_fixed_role_1'           = $row1['server_principal_is_fixed_role']
               'orphan_1'                                   = $row1['orphan']
               'database_name_2'                            = $row2['database_name']
               'database_principal_name_2'                  = $row2['database_principal_name']
               'database_principal_type_desc_2'             = $row2['database_principal_type_desc']
               'default_schema_name_2'                      = $row2['default_schema_name']
               'database_principal_is_fixed_role_2'         = $row2['database_principal_is_fixed_role']
               'authentication_type_desc_2'                 = $row2['authentication_type_desc']
               'database_principal_default_language_name_2' = $row2['database_principal_default_language_name']
               'default_language_lcid_2'                    = $row2['default_language_lcid']
               'allow_encrypted_value_modifications_2'      = $row2['allow_encrypted_value_modifications']
               'server_principal_name_2'                    = $row2['server_principal_name']
               'server_principal_type_desc_2'               = $row2['server_principal_type_desc']
               'is_disabled_2'                              = $row2['is_disabled']
               'default_database_name_2'                    = $row2['default_database_name']
               'server_principal_default_language_name_2'   = $row2['server_principal_default_language_name']
               'server_principal_is_fixed_role_2'           = $row2['server_principal_is_fixed_role']
               'orphan_2'                                   = $row2['orphan']
               'ServerName_2'                               = $row2['ServerName']
               'Server_2'                                   = $servers[1]
               'Comparison'                                 = $comparison
               'AlterSQL_2'                                 = $alterSQL2
            })
            $objList.Add($obj)
         } `
         -WhenNotMatched {
            param([int] $which, [Data.DataRow] $row)
            if ($row['orphan'] -eq 'SID does not match') {
               [string] $alterSQL = "USE [$($row2['database_name'])]; ALTER USER [$($row2['database_principal_name'])] WITH LOGIN = [$($row2['server_principal_name'])];"
            }
            else {
               [string] $alterSQL = ''
            }
            if ($which -eq 1) {
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                                = 'Extra / Missing'
                  'Server_1'                                   = $servers[0]
                  'ServerName_1'                               = $roW['ServerName']
                  'database_name_1'                            = $row['database_name']
                  'database_principal_name_1'                  = $row['database_principal_name']
                  'database_principal_type_desc_1'             = $row['database_principal_type_desc']
                  'default_schema_name_1'                      = $row['default_schema_name']
                  'database_principal_is_fixed_role_1'         = $row['database_principal_is_fixed_role']
                  'authentication_type_desc_1'                 = $row['authentication_type_desc']
                  'database_principal_default_language_name_1' = $row['database_principal_default_language_name']
                  'default_language_lcid_1'                    = $row['default_language_lcid']
                  'allow_encrypted_value_modifications_1'      = $row['allow_encrypted_value_modifications']
                  'server_principal_name_1'                    = $row['server_principal_name']
                  'server_principal_type_desc_1'               = $row['server_principal_type_desc']
                  'is_disabled_1'                              = $row['is_disabled']
                  'default_database_name_1'                    = $row['default_database_name']
                  'server_principal_default_language_name_1'   = $row['server_principal_default_language_name']
                  'server_principal_is_fixed_role_1'           = $row['server_principal_is_fixed_role']
                  'orphan_1'                                   = $row['orphan']
                  'database_name_2'                            = ''
                  'database_principal_name_2'                  = ''
                  'database_principal_type_desc_2'             = ''
                  'default_schema_name_2'                      = ''
                  'database_principal_is_fixed_role_2'         = ''
                  'authentication_type_desc_2'                 = ''
                  'database_principal_default_language_name_2' = ''
                  'default_language_lcid_2'                    = ''
                  'allow_encrypted_value_modifications_2'      = ''
                  'server_principal_name_2'                    = ''
                  'server_principal_type_desc_2'               = ''
                  'is_disabled_2'                              = ''
                  'default_database_name_2'                    = ''
                  'server_principal_default_language_name_2'   = ''
                  'server_principal_is_fixed_role_2'           = ''
                  'orphan_2'                                   = ''
                  'ServerName_2'                               = ''
                  'Server_2'                                   = $servers[1]
                  'Comparison'                                 = ''
                  'AlterSQL_2'                                 = $alterSQL
               })
            }
            else { # $which -eq 2
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                                = 'Missing / Extra'
                  'Server_1'                                   = $servers[0]
                  'ServerName_1'                               = ''
                  'database_name_1'                            = ''
                  'database_principal_name_1'                  = ''
                  'database_principal_type_desc_1'             = ''
                  'default_schema_name_1'                      = ''
                  'database_principal_is_fixed_role_1'         = ''
                  'authentication_type_desc_1'                 = ''
                  'database_principal_default_language_name_1' = ''
                  'default_language_lcid_1'                    = ''
                  'allow_encrypted_value_modifications_1'      = ''
                  'server_principal_name_1'                    = ''
                  'server_principal_type_desc_1'               = ''
                  'is_disabled_1'                              = ''
                  'default_database_name_1'                    = ''
                  'server_principal_default_language_name_1'   = ''
                  'server_principal_is_fixed_role_1'           = ''
                  'orphan_1'                                   = ''
                  'database_name_2'                            = $row['database_name']
                  'database_principal_name_2'                  = $row['database_principal_name']
                  'database_principal_type_desc_2'             = $row['database_principal_type_desc']
                  'default_schema_name_2'                      = $row['default_schema_name']
                  'database_principal_is_fixed_role_2'         = $row['database_principal_is_fixed_role']
                  'authentication_type_desc_2'                 = $row['authentication_type_desc']
                  'database_principal_default_language_name_2' = $row['database_principal_default_language_name']
                  'default_language_lcid_2'                    = $row['default_language_lcid']
                  'allow_encrypted_value_modifications_2'      = $row['allow_encrypted_value_modifications']
                  'server_principal_name_2'                    = $row['server_principal_name']
                  'server_principal_type_desc_2'               = $row['server_principal_type_desc']
                  'is_disabled_2'                              = $row['is_disabled']
                  'default_database_name_2'                    = $row['default_database_name']
                  'server_principal_default_language_name_2'   = $row['server_principal_default_language_name']
                  'server_principal_is_fixed_role_2'           = $row['server_principal_is_fixed_role']
                  'orphan_2'                                   = $row['orphan']
                  'ServerName_2'                               = $row['ServerName']
                  'Server_2'                                   = $servers[1]
                  'Comparison'                                 = ''
                  'AlterSQL_2'                                 = $alterSQL
               })
            }
            $objList.Add($obj)
         } # -WhenNotMatched

      $dataAdapters | % {
         $_.Dispose()
      }

      return $objList

   } # End

} # function Compare-DatabaseUsers


<# Database Roles
#>

function New-DataAdapterForDatabaseRoles {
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
   case
      when db_id() <= 4 then N'S ' + str(db_id(), 1)
      else N'U ' + lower(db_name())
   end [lower_database_type_and_id_or_name],
   db_name() [database_name],
   lower(dp1.[name]) [lower_role_name],
   dp1.[name] [role_name],
   dp1.[type_desc] [role_type_desc],
   dp1.[default_schema_name] [role_default_schema_name],
   dp1.[is_fixed_role] [role_is_fixed_role],
   dp1.[authentication_type_desc] [role_authentication_type_desc],
   dp1.[default_language_name] [role_default_language_name],
   dp1.[default_language_lcid] [role_default_language_lcid],
   dp1.[allow_encrypted_value_modifications] [role_allow_encrypted_value_modifications],
   sp.[name] [server_principal_name],
   sp.[type_desc] [server_principal_type_desc],
   sp.[is_disabled],
   sp.[default_database_name],
   sp.[default_language_name] [server_principal_default_language_name],
   sp.[is_fixed_role] [server_principal_is_fixed_role]
from [sys].[database_principals] dp1
left outer join [sys].[server_principals] sp
on sp.[sid] = dp1.[sid]
   or sp.[name] = dp1.[name]
where dp1.[type] = 'R'
order by case
      when db_id() <= 4 then N'S ' + str(db_id(), 1)
      else N'U ' + lower(db_name())
   end collate Latin1_General_BIN asc,
   lower(dp1.[name]) collate Latin1_General_BIN asc;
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
         [string[]] $matchColumns = 'lower_database_type_and_id_or_name', 'lower_role_name'
         [string[]] $compareColumns = 'role_type_desc', 'role_default_schema_name', 'role_is_fixed_role', 'role_authentication_type_desc', 'role_default_language_name', 'role_default_language_lcid', 'role_allow_encrypted_value_modifications', 'server_principal_name', 'server_principal_type_desc', 'is_disabled', 'default_database_name', 'server_principal_default_language_name', 'server_principal_is_fixed_role'
         return $dataAdapterList, $sqlStatementLocation, $matchColumns, $compareColumns
      }
      else {
         return $dataAdapterList, $sqlStatementLocation
      }

   } # End

} # function New-DataAdapterForDatabaseRoles


function Compare-DatabaseRoles {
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

      [Data.Common.DbDataAdapter[]] $dataAdapters, [Management.Automation.CallStackFrame] $sqlStatementLocation, [string[]] $matchColumns, [string[]] $compareColumns = New-DataAdapterForDatabaseRoles -Connection $dbConnList -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount

      [Collections.Generic.List[object]] $objList = New-Object -TypeName 'Collections.Generic.List[object]'

      Compare-DataFromTwoDataAdapters -ForEachDatabase -DataAdapters $dataAdapters -MatchColumns $matchColumns -CompareColumns $compareColumns -SQLStatementLocation $sqlStatementLocation -CallStackCount $CallStackCount `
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
               'MatchStatus'                                  = $match
               'Server_1'                                     = $servers[0]
               'ServerName_1'                                 = $row1['ServerName']
               'database_name_1'                              = $row1['database_name']
               'role_name_1'                                  = $row1['role_name']
               'role_type_desc_1'                             = $row1['role_type_desc']
               'role_default_schema_name_1'                   = $row1['role_default_schema_name']
               'role_is_fixed_role_1'                         = $row1['role_is_fixed_role']
               'role_authentication_type_desc_1'              = $row1['role_authentication_type_desc']
               'role_default_language_name_1'                 = $row1['role_default_language_name']
               'role_default_language_lcid_1'                 = $row1['role_default_language_lcid']
               'role_allow_encrypted_value_modifications_1'   = $row1['role_allow_encrypted_value_modifications']
               'server_principal_name_1'                      = $row1['server_principal_name']
               'server_principal_type_desc_1'                 = $row1['server_principal_type_desc']
               'is_disabled_1'                                = $row1['is_disabled']
               'default_database_name_1'                      = $row1['default_database_name']
               'server_principal_default_language_name_1'     = $row1['server_principal_default_language_name']
               'server_principal_is_fixed_role_1'             = $row1['server_principal_is_fixed_role']
               'database_name_2'                              = $row2['database_name']
               'role_name_2'                                  = $row2['role_name']
               'role_type_desc_2'                             = $row2['role_type_desc']
               'role_default_schema_name_2'                   = $row2['role_default_schema_name']
               'role_is_fixed_role_2'                         = $row2['role_is_fixed_role']
               'role_authentication_type_desc_2'              = $row2['role_authentication_type_desc']
               'role_default_language_name_2'                 = $row2['role_default_language_name']
               'role_default_language_lcid_2'                 = $row2['role_default_language_lcid']
               'role_allow_encrypted_value_modifications_2'   = $row2['role_allow_encrypted_value_modifications']
               'server_principal_name_2'                      = $row2['server_principal_name']
               'server_principal_type_desc_2'                 = $row2['server_principal_type_desc']
               'is_disabled_2'                                = $row2['is_disabled']
               'default_database_name_2'                      = $row2['default_database_name']
               'server_principal_default_language_name_2'     = $row2['server_principal_default_language_name']
               'server_principal_is_fixed_role_2'             = $row2['server_principal_is_fixed_role']
               'ServerName_2'                                 = $row2['ServerName']
               'Server_2'                                     = $servers[1]
               'Comparison'                                   = $comparison
            })
            $objList.Add($obj)
         } `
         -WhenNotMatched {
            param([int] $which, [Data.DataRow] $row)
            if ($which -eq 1) {
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                                  = 'Extra / Missing'
                  'Server_1'                                     = $servers[0]
                  'ServerName_1'                                 = $row1['ServerName']
                  'database_name_1'                              = $row['database_name']
                  'role_name_1'                                  = $row['role_name']
                  'role_type_desc_1'                             = $row['role_type_desc']
                  'role_default_schema_name_1'                   = $row['role_default_schema_name']
                  'role_is_fixed_role_1'                         = $row['role_is_fixed_role']
                  'role_authentication_type_desc_1'              = $row['role_authentication_type_desc']
                  'role_default_language_name_1'                 = $row['role_default_language_name']
                  'role_default_language_lcid_1'                 = $row['role_default_language_lcid']
                  'role_allow_encrypted_value_modifications_1'   = $row['role_allow_encrypted_value_modifications']
                  'server_principal_name_1'                      = $row['server_principal_name']
                  'server_principal_type_desc_1'                 = $row['server_principal_type_desc']
                  'is_disabled_1'                                = $row['is_disabled']
                  'default_database_name_1'                      = $row['default_database_name']
                  'server_principal_default_language_name_1'     = $row['server_principal_default_language_name']
                  'server_principal_is_fixed_role_1'             = $row['server_principal_is_fixed_role']
                  'database_name_2'                              = ''
                  'role_name_2'                                  = ''
                  'role_type_desc_2'                             = ''
                  'role_default_schema_name_2'                   = ''
                  'role_is_fixed_role_2'                         = ''
                  'role_authentication_type_desc_2'              = ''
                  'role_default_language_name_2'                 = ''
                  'role_default_language_lcid_2'                 = ''
                  'role_allow_encrypted_value_modifications_2'   = ''
                  'server_principal_name_2'                      = ''
                  'server_principal_type_desc_2'                 = ''
                  'is_disabled_2'                                = ''
                  'default_database_name_2'                      = ''
                  'server_principal_default_language_name_2'     = ''
                  'server_principal_is_fixed_role_2'             = ''
                  'ServerName_2'                                 = ''
                  'Server_2'                                     = $servers[1]
                  'Comparison'                                   = ''
               })
            }
            else { # $which -eq 2
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                                  = 'Missing / Extra'
                  'Server_1'                                     = $servers[0]
                  'database_name_1'                              = ''
                  'ServerName_1'                                 = ''
                  'role_name_1'                                  = ''
                  'role_type_desc_1'                             = ''
                  'role_default_schema_name_1'                   = ''
                  'role_is_fixed_role_1'                         = ''
                  'role_authentication_type_desc_1'              = ''
                  'role_default_language_name_1'                 = ''
                  'role_default_language_lcid_1'                 = ''
                  'role_allow_encrypted_value_modifications_1'   = ''
                  'server_principal_name_1'                      = ''
                  'server_principal_type_desc_1'                 = ''
                  'is_disabled_1'                                = ''
                  'default_database_name_1'                      = ''
                  'server_principal_default_language_name_1'     = ''
                  'server_principal_is_fixed_role_1'             = ''
                  'database_name_2'                              = $row['database_name']
                  'role_name_2'                                  = $row['role_name']
                  'role_type_desc_2'                             = $row['role_type_desc']
                  'role_default_schema_name_2'                   = $row['role_default_schema_name']
                  'role_is_fixed_role_2'                         = $row['role_is_fixed_role']
                  'role_authentication_type_desc_2'              = $row['role_authentication_type_desc']
                  'role_default_language_name_2'                 = $row['role_default_language_name']
                  'role_default_language_lcid_2'                 = $row['role_default_language_lcid']
                  'role_allow_encrypted_value_modifications_2'   = $row['role_allow_encrypted_value_modifications']
                  'server_principal_name_2'                      = $row['server_principal_name']
                  'server_principal_type_desc_2'                 = $row['server_principal_type_desc']
                  'is_disabled_2'                                = $row['is_disabled']
                  'default_database_name_2'                      = $row['default_database_name']
                  'server_principal_default_language_name_2'     = $row['server_principal_default_language_name']
                  'server_principal_is_fixed_role_2'             = $row['server_principal_is_fixed_role']
                  'ServerName_2'                                 = $row['ServerName']
                  'Server_2'                                     = $servers[1]
                  'Comparison'                                   = ''
               })
            }
            $objList.Add($obj)
         } # -WhenNotMatched

      $dataAdapters | % {
         $_.Dispose()
      }

      return $objList

   } # End

} # function Compare-DatabaseRoles



<# Database Role Members
#>

function New-DataAdapterForDatabaseRoleMembers {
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
   case
      when db_id() <= 4 then N'S ' + str(db_id(), 1)
      else N'U ' + lower(db_name())
   end [lower_database_type_and_id_or_name],
   db_name() [database_name],
   lower(dp1.[name]) [lower_role_name],
   dp1.[name] [role_name],
   dp1.[type_desc] [role_type_desc],
   dp1.[default_schema_name] [role_default_schema_name],
   dp1.[is_fixed_role] [role_is_fixed_role],
   dp1.[authentication_type_desc] [role_authentication_type_desc],
   dp1.[default_language_name] [role_default_language_name],
   dp1.[default_language_lcid] [role_default_language_lcid],
   dp1.[allow_encrypted_value_modifications] [role_allow_encrypted_value_modifications],
   lower(dp2.[name]) [lower_member_name],
   dp2.[name] [member_name],
   dp2.[type_desc] [member_type_desc],
   dp2.[default_schema_name] [member_default_schema_name],
   dp2.[is_fixed_role] [member_is_fixed_role],
   dp2.[authentication_type_desc] [member_authentication_type_desc],
   dp2.[default_language_name] [member_default_language_name],
   dp2.[default_language_lcid] [member_default_language_lcid],
   dp2.[allow_encrypted_value_modifications] [member_allow_encrypted_value_modifications],
   sp.[name] [server_principal_name],
   sp.[type_desc] [server_principal_type_desc],
   sp.[is_disabled],
   sp.[default_database_name],
   sp.[default_language_name] [server_principal_default_language_name],
   sp.[is_fixed_role] [server_principal_is_fixed_role],
   case
      when drm.[member_principal_id] is null
      then N''
      when sp.[sid] is null
      then N'Missing Login'
      when dp2.[type] = 'S' and dp2.[principal_id] > 4 and dp2.[authentication_type] = 1 and dp2.[name] not like N'##MS\_%' escape N'\' and dp2.[sid] != sp.[sid]
      then N'SID does not match'
      else N''
   end [orphan]
from [sys].[database_role_members] drm
left outer join [sys].[database_principals] dp1
on dp1.[principal_id] = drm.[role_principal_id]
left outer join [sys].[database_principals] dp2
on dp2.[principal_id] = drm.[member_principal_id]
left outer join [sys].[server_principals] sp
on sp.[sid] = dp2.[sid]
   or sp.[name] = dp2.[name]
where dp1.[type] = 'R'
order by case
      when db_id() <= 4 then N'S ' + str(db_id(), 1)
      else N'U ' + lower(db_name())
   end collate Latin1_General_BIN asc,
   lower(dp1.[name]) collate Latin1_General_BIN asc,
   lower(dp2.[name]) collate Latin1_General_BIN asc;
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
         [string[]] $matchColumns = 'lower_database_type_and_id_or_name', 'lower_role_name', 'lower_member_name'
         [string[]] $compareColumns = 'role_type_desc', 'role_default_schema_name', 'role_is_fixed_role', 'role_authentication_type_desc', 'role_default_language_name', 'role_default_language_lcid', 'role_allow_encrypted_value_modifications', 'member_type_desc', 'member_default_schema_name', 'member_is_fixed_role', 'member_authentication_type_desc', 'member_default_language_name', 'member_default_language_lcid', 'member_allow_encrypted_value_modifications', 'server_principal_name', 'server_principal_type_desc', 'is_disabled', 'default_database_name', 'server_principal_default_language_name', 'server_principal_is_fixed_role', 'orphan'
         return $dataAdapterList, $sqlStatementLocation, $matchColumns, $compareColumns
      }
      else {
         return $dataAdapterList, $sqlStatementLocation
      }

   } # End

} # function New-DataAdapterForDatabaseRoleMembers


function Compare-DatabaseRoleMembers {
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

      [Data.Common.DbDataAdapter[]] $dataAdapters, [Management.Automation.CallStackFrame] $sqlStatementLocation, [string[]] $matchColumns, [string[]] $compareColumns = New-DataAdapterForDatabaseRoleMembers -Connection $dbConnList -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount

      [Collections.Generic.List[object]] $objList = New-Object -TypeName 'Collections.Generic.List[object]'

      Compare-DataFromTwoDataAdapters -ForEachDatabase -DataAdapters $dataAdapters -MatchColumns $matchColumns -CompareColumns $compareColumns -SQLStatementLocation $sqlStatementLocation -CallStackCount $CallStackCount `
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
               'MatchStatus'                                  = $match
               'Server_1'                                     = $servers[0]
               'ServerName_1'                                 = $row1['ServerName']
               'database_name_1'                              = $row1['database_name']
               'role_name_1'                                  = $row1['role_name']
               'role_type_desc_1'                             = $row1['role_type_desc']
               'role_default_schema_name_1'                   = $row1['role_default_schema_name']
               'role_is_fixed_role_1'                         = $row1['role_is_fixed_role']
               'role_authentication_type_desc_1'              = $row1['role_authentication_type_desc']
               'role_default_language_name_1'                 = $row1['role_default_language_name']
               'role_default_language_lcid_1'                 = $row1['role_default_language_lcid']
               'role_allow_encrypted_value_modifications_1'   = $row1['role_allow_encrypted_value_modifications']
               'member_name_1'                                = $row1['member_name']
               'member_type_desc_1'                           = $row1['member_type_desc']
               'member_default_schema_name_1'                 = $row1['member_default_schema_name']
               'member_is_fixed_role_1'                       = $row1['member_is_fixed_role']
               'member_authentication_type_desc_1'            = $row1['member_authentication_type_desc']
               'member_default_language_name_1'               = $row1['member_default_language_name']
               'member_default_language_lcid_1'               = $row1['member_default_language_lcid']
               'member_allow_encrypted_value_modifications_1' = $row1['member_allow_encrypted_value_modifications']
               'server_principal_name_1'                      = $row1['server_principal_name']
               'server_principal_type_desc_1'                 = $row1['server_principal_type_desc']
               'is_disabled_1'                                = $row1['is_disabled']
               'default_database_name_1'                      = $row1['default_database_name']
               'server_principal_default_language_name_1'     = $row1['server_principal_default_language_name']
               'server_principal_is_fixed_role_1'             = $row1['server_principal_is_fixed_role']
               'orphan_1'                                     = $row1['orphan']
               'database_name_2'                              = $row2['database_name']
               'role_name_2'                                  = $row2['role_name']
               'role_type_desc_2'                             = $row2['role_type_desc']
               'role_default_schema_name_2'                   = $row2['role_default_schema_name']
               'role_is_fixed_role_2'                         = $row2['role_is_fixed_role']
               'role_authentication_type_desc_2'              = $row2['role_authentication_type_desc']
               'role_default_language_name_2'                 = $row2['role_default_language_name']
               'role_default_language_lcid_2'                 = $row2['role_default_language_lcid']
               'role_allow_encrypted_value_modifications_2'   = $row2['role_allow_encrypted_value_modifications']
               'member_name_2'                                = $row2['member_name']
               'member_type_desc_2'                           = $row2['member_type_desc']
               'member_default_schema_name_2'                 = $row2['member_default_schema_name']
               'member_is_fixed_role_2'                       = $row2['member_is_fixed_role']
               'member_authentication_type_desc_2'            = $row2['member_authentication_type_desc']
               'member_default_language_name_2'               = $row2['member_default_language_name']
               'member_default_language_lcid_2'               = $row2['member_default_language_lcid']
               'member_allow_encrypted_value_modifications_2' = $row2['member_allow_encrypted_value_modifications']
               'server_principal_name_2'                      = $row2['server_principal_name']
               'server_principal_type_desc_2'                 = $row2['server_principal_type_desc']
               'is_disabled_2'                                = $row2['is_disabled']
               'default_database_name_2'                      = $row2['default_database_name']
               'server_principal_default_language_name_2'     = $row2['server_principal_default_language_name']
               'server_principal_is_fixed_role_2'             = $row2['server_principal_is_fixed_role']
               'orphan_2'                                     = $row2['orphan']
               'ServerName_2'                                 = $row2['ServerName']
               'Server_2'                                     = $servers[1]
               'Comparison'                                   = $comparison
            })
            $objList.Add($obj)
         } `
         -WhenNotMatched {
            param([int] $which, [Data.DataRow] $row)
            if ($which -eq 1) {
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                                  = 'Extra / Missing'
                  'Server_1'                                     = $servers[0]
                  'ServerName_1'                                 = $row['ServerName']
                  'database_name_1'                              = $row['database_name']
                  'role_name_1'                                  = $row['role_name']
                  'role_type_desc_1'                             = $row['role_type_desc']
                  'role_default_schema_name_1'                   = $row['role_default_schema_name']
                  'role_is_fixed_role_1'                         = $row['role_is_fixed_role']
                  'role_authentication_type_desc_1'              = $row['role_authentication_type_desc']
                  'role_default_language_name_1'                 = $row['role_default_language_name']
                  'role_default_language_lcid_1'                 = $row['role_default_language_lcid']
                  'role_allow_encrypted_value_modifications_1'   = $row['role_allow_encrypted_value_modifications']
                  'member_name_1'                                = $row['member_name']
                  'member_type_desc_1'                           = $row['member_type_desc']
                  'member_default_schema_name_1'                 = $row['member_default_schema_name']
                  'member_is_fixed_role_1'                       = $row['member_is_fixed_role']
                  'member_authentication_type_desc_1'            = $row['member_authentication_type_desc']
                  'member_default_language_name_1'               = $row['member_default_language_name']
                  'member_default_language_lcid_1'               = $row['member_default_language_lcid']
                  'member_allow_encrypted_value_modifications_1' = $row['member_allow_encrypted_value_modifications']
                  'server_principal_name_1'                      = $row['server_principal_name']
                  'server_principal_type_desc_1'                 = $row['server_principal_type_desc']
                  'is_disabled_1'                                = $row['is_disabled']
                  'default_database_name_1'                      = $row['default_database_name']
                  'server_principal_default_language_name_1'     = $row['server_principal_default_language_name']
                  'server_principal_is_fixed_role_1'             = $row['server_principal_is_fixed_role']
                  'orphan_1'                                     = $row['orphan']
                  'database_name_2'                              = ''
                  'role_name_2'                                  = ''
                  'role_type_desc_2'                             = ''
                  'role_default_schema_name_2'                   = ''
                  'role_is_fixed_role_2'                         = ''
                  'role_authentication_type_desc_2'              = ''
                  'role_default_language_name_2'                 = ''
                  'role_default_language_lcid_2'                 = ''
                  'role_allow_encrypted_value_modifications_2'   = ''
                  'member_name_2'                                = ''
                  'member_type_desc_2'                           = ''
                  'member_default_schema_name_2'                 = ''
                  'member_is_fixed_role_2'                       = ''
                  'member_authentication_type_desc_2'            = ''
                  'member_default_language_name_2'               = ''
                  'member_default_language_lcid_2'               = ''
                  'member_allow_encrypted_value_modifications_2' = ''
                  'server_principal_name_2'                      = ''
                  'server_principal_type_desc_2'                 = ''
                  'is_disabled_2'                                = ''
                  'default_database_name_2'                      = ''
                  'server_principal_default_language_name_2'     = ''
                  'server_principal_is_fixed_role_2'             = ''
                  'orphan_2'                                     = ''
                  'ServerName_2'                                 = ''
                  'Server_2'                                     = $servers[1]
                  'Comparison'                                   = ''
               })
            }
            else { # $which -eq 2
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                                  = 'Missing / Extra'
                  'Server_1'                                     = $servers[0]
                  'ServerName_1'                                 = ''
                  'database_name_1'                              = ''
                  'role_name_1'                                  = ''
                  'role_type_desc_1'                             = ''
                  'role_default_schema_name_1'                   = ''
                  'role_is_fixed_role_1'                         = ''
                  'role_authentication_type_desc_1'              = ''
                  'role_default_language_name_1'                 = ''
                  'role_default_language_lcid_1'                 = ''
                  'role_allow_encrypted_value_modifications_1'   = ''
                  'member_name_1'                                = ''
                  'member_type_desc_1'                           = ''
                  'member_default_schema_name_1'                 = ''
                  'member_is_fixed_role_1'                       = ''
                  'member_authentication_type_desc_1'            = ''
                  'member_default_language_name_1'               = ''
                  'member_default_language_lcid_1'               = ''
                  'member_allow_encrypted_value_modifications_1' = ''
                  'server_principal_name_1'                      = ''
                  'server_principal_type_desc_1'                 = ''
                  'is_disabled_1'                                = ''
                  'default_database_name_1'                      = ''
                  'server_principal_default_language_name_1'     = ''
                  'server_principal_is_fixed_role_1'             = ''
                  'orphan_1'                                     = ''
                  'database_name_2'                              = $row['database_name']
                  'role_name_2'                                  = $row['role_name']
                  'role_type_desc_2'                             = $row['role_type_desc']
                  'role_default_schema_name_2'                   = $row['role_default_schema_name']
                  'role_is_fixed_role_2'                         = $row['role_is_fixed_role']
                  'role_authentication_type_desc_2'              = $row['role_authentication_type_desc']
                  'role_default_language_name_2'                 = $row['role_default_language_name']
                  'role_default_language_lcid_2'                 = $row['role_default_language_lcid']
                  'role_allow_encrypted_value_modifications_2'   = $row['role_allow_encrypted_value_modifications']
                  'member_name_2'                                = $row['member_name']
                  'member_type_desc_2'                           = $row['member_type_desc']
                  'member_default_schema_name_2'                 = $row['member_default_schema_name']
                  'member_is_fixed_role_2'                       = $row['member_is_fixed_role']
                  'member_authentication_type_desc_2'            = $row['member_authentication_type_desc']
                  'member_default_language_name_2'               = $row['member_default_language_name']
                  'member_default_language_lcid_2'               = $row['member_default_language_lcid']
                  'member_allow_encrypted_value_modifications_2' = $row['member_allow_encrypted_value_modifications']
                  'server_principal_name_2'                      = $row['server_principal_name']
                  'server_principal_type_desc_2'                 = $row['server_principal_type_desc']
                  'is_disabled_2'                                = $row['is_disabled']
                  'default_database_name_2'                      = $row['default_database_name']
                  'server_principal_default_language_name_2'     = $row['server_principal_default_language_name']
                  'server_principal_is_fixed_role_2'             = $row['server_principal_is_fixed_role']
                  'orphan_2'                                     = $row['orphan']
                  'ServerName_2'                                 = $row['ServerName']
                  'Server_2'                                     = $servers[1]
                  'Comparison'                                   = ''
               })
            }
            $objList.Add($obj)
         } # -WhenNotMatched

      $dataAdapters | % {
         $_.Dispose()
      }

      return $objList

   } # End

} # function Compare-DatabaseRoleMembers


<# Database Permissions
#>

function New-DataAdapterForDatabasePermissions {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.Common.DbDataAdapter[]], [Management.Automation.CallStackFrame])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Position = 1, Mandatory = $false, ValueFromPipeline = $false)]
      [string] $User = [NullString]::Value,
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
            'Npgsql.NpgsqlConnection' {
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -Query @'
select version(), current_database();
'@
            }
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
      when s.[securable_type] is not null
      then s.[securable_type]
      when dp.[major_id] < 0
      then N''
   end [securable_type],
   case
      when s.[securable_type_desc] is not null
      then s.[securable_type_desc]
      when dp.[major_id] < 0
      then N'SYSTEM VIEW'
   end [securable_type_desc],
   lower(case
      when s.[securable_schema_name] is not null
      then s.[securable_schema_name]
      when dp.[major_id] < 0
      then object_schema_name(dp.[major_id])
   end) [lower_securable_schema_name],
   case
      when s.[securable_schema_name] is not null
      then s.[securable_schema_name]
      when dp.[major_id] < 0
      then object_schema_name(dp.[major_id])
   end [securable_schema_name],
   case
      when s.[major_id] is not null
      then s.[major_id]
      when dp.[major_id] < 0 and dp.[class] = 0
      then db_id()
      when dp.[major_id] < 0
      then dp.[major_id]
   end [securable_major_id],
   lower(case
      when s.[securable_name] is not null
      then s.[securable_name]
      when dp.[major_id] < 0
      then object_name(dp.[major_id])
   end) [lower_securable_name],
   case
      when s.[securable_name] is not null
      then s.[securable_name]
      when dp.[major_id] < 0
      then object_name(dp.[major_id])
   end [securable_name],
   case
      when s.[minor_id] is not null
      then s.[minor_id]
      when dp.[major_id] < 0
      then dp.[minor_id]
   end [securable_minor_id],
   lower(case
      when s.[column_name] is not null
      then s.[column_name]
      when dp.[major_id] < 0
      then N''
   end) [lower_column_name],
   case
      when s.[column_name] is not null
      then s.[column_name]
      when dp.[major_id] < 0
      then N''
   end [column_name],
   case
      when s.[securable_qualified_name] is not null
      then s.[securable_qualified_name]
      when dp.[major_id] < 0
      then concat(object_schema_name(dp.[major_id]), N'.', object_name(dp.[major_id]))
   end [securable_qualified_name],
   s.[owner_sid],
   s.[owner_principal_id],
   s.[alternate_owner_principal_id],
   case
      when s.[owner_name] is not null
      then s.[owner_name]
      when object_schema_name(dp.[major_id]) = N'sys'
      then dpsys.[name]
   end [owner_name],
   case
      when s.[owner_type] is not null
      then s.[owner_type]
      when object_schema_name(dp.[major_id]) = N'sys'
      then dpsys.[type]
   end[owner_type],
   case
      when s.[owner_type_desc] is not null
      then s.[owner_type_desc]
      when object_schema_name(dp.[major_id]) = N'sys'
      then dpsys.[type_desc]
   end [owner_type_desc],
   case
      when s.[owner_is_fixed_role] is not null
      then s.[owner_is_fixed_role]
      when object_schema_name(dp.[major_id]) = N'sys'
      then dpsys.[is_fixed_role]
   end [owner_is_fixed_role],
   case
      when s.[owner_authentication_type] is not null
      then s.[owner_authentication_type]
      when object_schema_name(dp.[major_id]) = N'sys'
      then dpsys.[authentication_type]
   end [owner_authentication_type],
   case
      when s.[owner_authentication_type_desc] is not null
      then s.[owner_authentication_type_desc]
      when object_schema_name(dp.[major_id]) = N'sys'
      then dpsys.[authentication_type_desc]
   end [owner_authentication_type_desc],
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
left outer join [sys].[database_principals] dpsys
on dpsys.[name] = N'sys'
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
      sp0.[principal_id] [owner_principal_id],
      NULL [alternate_owner_principal_id],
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
      s1a.[principal_id] [owner_principal_id],
      ao1a.[principal_id] [alternate_owner_principal_id],
      dp1a.[name] [owner_name],
      dp1a.[type] [owner_type],
      case
         when dp1a.[type_desc] is not null then dp1a.[type_desc]
         when ao1a.[is_ms_shipped] = 1 then N'is_ms_shipped'
      end [owner_type_desc],
      dp1a.[is_fixed_role] [owner_is_fixed_role],
      dp1a.[authentication_type] [owner_authentication_type],
      dp1a.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[all_objects] ao1a
   left outer join [sys].[schemas] s1a
   on s1a.[schema_id] = ao1a.[schema_id]
   left outer join [sys].[database_principals] dp1a
   on dp1a.[principal_id] = case
         when ao1a.[principal_id] is not null then ao1a.[principal_id]
         else s1a.[principal_id]
      end
   union all
   select 1 [class],
      ao1b.[type] [securable_type],
      concat(ao1b.[type_desc], N' COLUMN') [securable_type_desc],
      object_schema_name(ao1b.[object_id]) [securable_schema_name],
      ao1b.[object_id] [major_id],
      ao1b.[name] [securable_name],
      ac1b.[column_id] [minor_id],
      ac1b.[name] [column_name],
      concat(object_schema_name(ao1b.[object_id]), N'.', ao1b.[name], N'.', ac1b.[name]) [securable_qualified_name],
      NULL [owner_sid],
      s1b.[principal_id] [owner_principal_id],
      ao1b.[principal_id] [alternate_owner_principal_id],
      dp1b.[name] [owner_name],
      dp1b.[type] [owner_type],
      case
         when dp1b.[type_desc] is not null then dp1b.[type_desc]
         when ao1b.[is_ms_shipped] = 1 then N'is_ms_shipped'
      end [owner_type_desc],
      dp1b.[is_fixed_role] [owner_is_fixed_role],
      dp1b.[authentication_type] [owner_authentication_type],
      dp1b.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[all_objects] ao1b
   inner join [sys].[all_columns] ac1b
   on ac1b.[object_id] = ao1b.[object_id]
   left outer join [sys].[schemas] s1b
   on s1b.[schema_id] = ao1b.[schema_id]
   left outer join [sys].[database_principals] dp1b
   on dp1b.[principal_id] = case
         when ao1b.[principal_id] is not null then ao1b.[principal_id]
         else s1b.[principal_id]
      end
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
      NULL [alternate_owner_principal_id],
      dp3.[name] [owner_name],
      dp3.[type] [owner_type],
      dp3.[type_desc] [owner_type_desc],
      dp3.[is_fixed_role] [owner_is_fixed_role],
      dp3.[authentication_type] [owner_authentication_type],
      dp3.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[schemas] s3
   left outer join [sys].[database_principals] dp3
   on dp3.[principal_id] = s3.[principal_id]
   union all
   select 4 [class],
      dp4a.[type] [securable_type],
      concat(N'DATABASE_PRINCIPAL', N' ', dp4a.[type_desc]) [securable_type_desc],
      NULL [securable_schema_name],
      dp4a.[principal_id] [major_id],
      dp4a.[name] [securable_name],
      0 [minor_id],
      NULL [column_name],
      dp4a.[name] [securable_qualified_name],
      NULL [owner_sid],
      dp4a.[owning_principal_id] [owner_principal_id],
      NULL [alternate_owner_principal_id],
      dp4b.[name] [owner_name],
      dp4b.[type] [owner_type],
      dp4b.[type_desc] [owner_type_desc],
      dp4b.[is_fixed_role] [owner_is_fixed_role],
      dp4b.[authentication_type] [owner_authentication_type],
      dp4b.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[database_principals] dp4a
   left outer join [sys].[database_principals] dp4b
   on dp4b.[principal_id] = case
         when dp4a.[owning_principal_id] is null and dp4a.[is_fixed_role] = 1
         then 1
         else dp4a.[owning_principal_id]
      end
   union all
   select 6 [class],
      N'' [securable_type],
      N'TYPE' [securable_type_desc],
      s6.[name] [securable_schema_name],
      t.[user_type_id] [major_id],
      t.[name] [securable_name],
      0 [minor_id],
      NULL [column_name],
      concat(schema_id(t.[schema_id]), N'.', t.[name]) [securable_qualified_name],
      NULL [owner_sid],
      s6.[principal_id] [owner_principal_id],
      t.[principal_id] [alternate_owner_principal_id],
      dp6.[name] [owner_name],
      dp6.[type] [owner_type],
      dp6.[type_desc] [owner_type_desc],
      dp6.[is_fixed_role] [owner_is_fixed_role],
      dp6.[authentication_type] [owner_authentication_type],
      dp6.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[types] t
   left outer join [sys].[schemas] s6
   on s6.[schema_id] = t.[schema_id]
   left outer join [sys].[database_principals] dp6
   on dp6.[principal_id] = case
         when t.[principal_id] is not null then t.[principal_id]
         else s6.[principal_id]
      end
   union all
   select 10 [class],
      N'' [securable_type],
      N'XML_SCHEMA_COLLECTION' [securable_type_desc],
      s10.[name] [securable_schema_name],
      xsc.[xml_collection_id] [major_id],
      xsc.[name] [securable_name],
      0 [minor_id],
      NULL [column_name],
      concat(s10.[name], N'.', xsc.[name]) [securable_qualified_name],
      NULL [owner_sid],
      s10.[principal_id] [owner_principal_id],
      xsc.[principal_id] [alternate_owner_principal_id],
      dp10.[name] [owner_name],
      dp10.[type] [owner_type],
      dp10.[type_desc] [owner_type_desc],
      dp10.[is_fixed_role] [owner_is_fixed_role],
      dp10.[authentication_type] [owner_authentication_type],
      dp10.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[xml_schema_collections] xsc
   left outer join [sys].[schemas] s10
   on s10.[schema_id] = xsc.[schema_id]
   left outer join [sys].[database_principals] dp10
   on dp10.[principal_id] = case
         when xsc.[principal_id] is not null then xsc.[principal_id]
         else s10.[principal_id]
      end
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
      when s.[securable_type] is not null
      then s.[securable_type]
      when dp.[major_id] < 0
      then N''
   end [securable_type],
   case
      when s.[securable_type_desc] is not null
      then s.[securable_type_desc]
      when dp.[major_id] < 0
      then N'SYSTEM VIEW'
   end [securable_type_desc],
   lower(case
      when s.[securable_schema_name] is not null
      then s.[securable_schema_name]
      when dp.[major_id] < 0
      then object_schema_name(dp.[major_id])
   end) [lower_securable_schema_name],
   case
      when s.[securable_schema_name] is not null
      then s.[securable_schema_name]
      when dp.[major_id] < 0
      then object_schema_name(dp.[major_id])
   end [securable_schema_name],
   case
      when s.[major_id] is not null
      then s.[major_id]
      when dp.[major_id] < 0 and dp.[class] = 0
      then db_id()
      when dp.[major_id] < 0
      then dp.[major_id]
   end [securable_major_id],
   lower(case
      when s.[securable_name] is not null
      then s.[securable_name]
      when dp.[major_id] < 0
      then object_name(dp.[major_id])
   end) [lower_securable_name],
   case
      when s.[securable_name] is not null
      then s.[securable_name]
      when dp.[major_id] < 0
      then object_name(dp.[major_id])
   end [securable_name],
   case
      when s.[minor_id] is not null
      then s.[minor_id]
      when dp.[major_id] < 0
      then dp.[minor_id]
   end [securable_minor_id],
   lower(case
      when s.[column_name] is not null
      then s.[column_name]
      when dp.[major_id] < 0
      then N''
   end) [lower_column_name],
   case
      when s.[column_name] is not null
      then s.[column_name]
      when dp.[major_id] < 0
      then N''
   end [column_name],
   case
      when s.[securable_qualified_name] is not null
      then s.[securable_qualified_name]
      when dp.[major_id] < 0
      then concat(object_schema_name(dp.[major_id]), N'.', object_name(dp.[major_id]))
   end [securable_qualified_name],
   s.[owner_sid],
   s.[owner_principal_id],
   s.[alternate_owner_principal_id],
   case
      when s.[owner_name] is not null
      then s.[owner_name]
      when object_schema_name(dp.[major_id]) = N'sys'
      then dpsys.[name]
   end [owner_name],
   case
      when s.[owner_type] is not null
      then s.[owner_type]
      when object_schema_name(dp.[major_id]) = N'sys'
      then dpsys.[type]
   end[owner_type],
   case
      when s.[owner_type_desc] is not null
      then s.[owner_type_desc]
      when object_schema_name(dp.[major_id]) = N'sys'
      then dpsys.[type_desc]
   end [owner_type_desc],
   case
      when s.[owner_is_fixed_role] is not null
      then s.[owner_is_fixed_role]
      when object_schema_name(dp.[major_id]) = N'sys'
      then dpsys.[is_fixed_role]
   end [owner_is_fixed_role],
   case
      when s.[owner_authentication_type] is not null
      then s.[owner_authentication_type]
      when object_schema_name(dp.[major_id]) = N'sys'
      then dpsys.[authentication_type]
   end [owner_authentication_type],
   case
      when s.[owner_authentication_type_desc] is not null
      then s.[owner_authentication_type_desc]
      when object_schema_name(dp.[major_id]) = N'sys'
      then dpsys.[authentication_type_desc]
   end [owner_authentication_type_desc],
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
left outer join [sys].[database_principals] dpsys
on dpsys.[name] = N'sys'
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
      sp0.[principal_id] [owner_principal_id],
      NULL [alternate_owner_principal_id],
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
      s1a.[principal_id] [owner_principal_id],
      ao1a.[principal_id] [alternate_owner_principal_id],
      dp1a.[name] [owner_name],
      dp1a.[type] [owner_type],
      case
         when dp1a.[type_desc] is not null then dp1a.[type_desc]
         when ao1a.[is_ms_shipped] = 1 then N'is_ms_shipped'
      end [owner_type_desc],
      dp1a.[is_fixed_role] [owner_is_fixed_role],
      dp1a.[authentication_type] [owner_authentication_type],
      dp1a.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[all_objects] ao1a
   left outer join [sys].[schemas] s1a
   on s1a.[schema_id] = ao1a.[schema_id]
   left outer join [sys].[database_principals] dp1a
   on dp1a.[principal_id] = case
         when ao1a.[principal_id] is not null then ao1a.[principal_id]
         else s1a.[principal_id]
      end
   union all
   select 1 [class],
      ao1b.[type] [securable_type],
      concat(ao1b.[type_desc], N' COLUMN') [securable_type_desc],
      object_schema_name(ao1b.[object_id]) [securable_schema_name],
      ao1b.[object_id] [major_id],
      ao1b.[name] [securable_name],
      ac1b.[column_id] [minor_id],
      ac1b.[name] [column_name],
      concat(object_schema_name(ao1b.[object_id]), N'.', ao1b.[name], N'.', ac1b.[name]) [securable_qualified_name],
      NULL [owner_sid],
      s1b.[principal_id] [owner_principal_id],
      ao1b.[principal_id] [alternate_owner_principal_id],
      dp1b.[name] [owner_name],
      dp1b.[type] [owner_type],
      case
         when dp1b.[type_desc] is not null then dp1b.[type_desc]
         when ao1b.[is_ms_shipped] = 1 then N'is_ms_shipped'
      end [owner_type_desc],
      dp1b.[is_fixed_role] [owner_is_fixed_role],
      dp1b.[authentication_type] [owner_authentication_type],
      dp1b.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[all_objects] ao1b
   inner join [sys].[all_columns] ac1b
   on ac1b.[object_id] = ao1b.[object_id]
   left outer join [sys].[schemas] s1b
   on s1b.[schema_id] = ao1b.[schema_id]
   left outer join [sys].[database_principals] dp1b
   on dp1b.[principal_id] = case
         when ao1b.[principal_id] is not null then ao1b.[principal_id]
         else s1b.[principal_id]
      end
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
      NULL [alternate_owner_principal_id],
      dp3.[name] [owner_name],
      dp3.[type] [owner_type],
      dp3.[type_desc] [owner_type_desc],
      dp3.[is_fixed_role] [owner_is_fixed_role],
      dp3.[authentication_type] [owner_authentication_type],
      dp3.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[schemas] s3
   left outer join [sys].[database_principals] dp3
   on dp3.[principal_id] = s3.[principal_id]
   union all
   select 4 [class],
      dp4a.[type] [securable_type],
      concat(N'DATABASE_PRINCIPAL', N' ', dp4a.[type_desc]) [securable_type_desc],
      NULL [securable_schema_name],
      dp4a.[principal_id] [major_id],
      dp4a.[name] [securable_name],
      0 [minor_id],
      NULL [column_name],
      dp4a.[name] [securable_qualified_name],
      NULL [owner_sid],
      dp4a.[owning_principal_id] [owner_principal_id],
      NULL [alternate_owner_principal_id],
      dp4b.[name] [owner_name],
      dp4b.[type] [owner_type],
      dp4b.[type_desc] [owner_type_desc],
      dp4b.[is_fixed_role] [owner_is_fixed_role],
      dp4b.[authentication_type] [owner_authentication_type],
      dp4b.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[database_principals] dp4a
   left outer join [sys].[database_principals] dp4b
   on dp4b.[principal_id] = case
         when dp4a.[owning_principal_id] is null and dp4a.[is_fixed_role] = 1
         then 1
         else dp4a.[owning_principal_id]
      end
   union all
   select 6 [class],
      N'' [securable_type],
      N'TYPE' [securable_type_desc],
      s6.[name] [securable_schema_name],
      t.[user_type_id] [major_id],
      t.[name] [securable_name],
      0 [minor_id],
      NULL [column_name],
      concat(schema_id(t.[schema_id]), N'.', t.[name]) [securable_qualified_name],
      NULL [owner_sid],
      s6.[principal_id] [owner_principal_id],
      t.[principal_id] [alternate_owner_principal_id],
      dp6.[name] [owner_name],
      dp6.[type] [owner_type],
      dp6.[type_desc] [owner_type_desc],
      dp6.[is_fixed_role] [owner_is_fixed_role],
      dp6.[authentication_type] [owner_authentication_type],
      dp6.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[types] t
   left outer join [sys].[schemas] s6
   on s6.[schema_id] = t.[schema_id]
   left outer join [sys].[database_principals] dp6
   on dp6.[principal_id] = case
         when t.[principal_id] is not null then t.[principal_id]
         else s6.[principal_id]
      end
   union all
   select 10 [class],
      N'' [securable_type],
      N'XML_SCHEMA_COLLECTION' [securable_type_desc],
      s10.[name] [securable_schema_name],
      xsc.[xml_collection_id] [major_id],
      xsc.[name] [securable_name],
      0 [minor_id],
      NULL [column_name],
      concat(s10.[name], N'.', xsc.[name]) [securable_qualified_name],
      NULL [owner_sid],
      s10.[principal_id] [owner_principal_id],
      xsc.[principal_id] [alternate_owner_principal_id],
      dp10.[name] [owner_name],
      dp10.[type] [owner_type],
      dp10.[type_desc] [owner_type_desc],
      dp10.[is_fixed_role] [owner_is_fixed_role],
      dp10.[authentication_type] [owner_authentication_type],
      dp10.[authentication_type_desc] [owner_authentication_type_desc]
   from [sys].[xml_schema_collections] xsc
   left outer join [sys].[schemas] s10
   on s10.[schema_id] = xsc.[schema_id]
   left outer join [sys].[database_principals] dp10
   on dp10.[principal_id] = case
         when xsc.[principal_id] is not null then xsc.[principal_id]
         else s10.[principal_id]
      end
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
                  Get-CallStackFunctionAndLocation -CallStackFrame $csfSQL -CallStackCount $CallStackCount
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
         [string[]] $matchColumns = 'lower_database_type_and_id_or_name', 'class_with_desc', 'lower_securable_schema_name', 'lower_securable_name', 'lower_column_name', 'grantee_type', 'lower_grantee_name', 'permission_name'
         [string[]] $compareColumns = 'major_type', 'securable_type', 'securable_type_desc', 'securable_qualified_name', 'owner_name', 'owner_type', 'owner_type_desc', 'owner_is_fixed_role', 'owner_authentication_type', 'owner_authentication_type_desc', 'state', 'state_desc', 'grantee_name', 'grantee_type', 'grantee_type_desc', 'grantee_is_fixed_role', 'grantee_authentication_type', 'grantee_authentication_type_desc', 'grantor_name', 'grantor_type', 'grantor_type_desc', 'grantor_is_fixed_role', 'grantor_authentication_type', 'grantor_authentication_type_desc'
         return $dataAdapterList, $sqlStatementLocation, $matchColumns, $compareColumns
      }
      else {
         return $dataAdapterList, $sqlStatementLocation
      }

   } # End

} # function New-DataAdapterForDatabasePermissions


function Compare-DatabasePermissions {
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

      [Data.Common.DbDataAdapter[]] $dataAdapters, [Management.Automation.CallStackFrame] $sqlStatementLocation, [string[]] $matchColumns, [string[]] $compareColumns = New-DataAdapterForDatabasePermissions -Connection $dbConnList -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount

      [Collections.Generic.List[object]] $objList = New-Object -TypeName 'Collections.Generic.List[object]'

      Compare-DataFromTwoDataAdapters -ForEachDatabase -DataAdapters $dataAdapters -MatchColumns $matchColumns -CompareColumns $compareColumns -SQLStatementLocation $sqlStatementLocation -CallStackCount $CallStackCount `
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
               'owner_sid_1'                        = $row1['owner_sid']
               'owner_principal_id_1'               = $row1['owner_principal_id']
               'alternate_owner_principal_id_1'     = $row1['alternate_owner_principal_id']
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
               'owner_sid_2'                        = $row2['owner_sid']
               'owner_principal_id_2'               = $row2['owner_principal_id']
               'alternate_owner_principal_id_2'     = $row2['alternate_owner_principal_id']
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
                  'owner_sid_1'                        = $row['owner_sid']
                  'owner_principal_id_1'               = $row['owner_principal_id']
                  'alternate_owner_principal_id_1'     = $row['alternate_owner_principal_id']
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
                  'owner_sid_2'                        = ''
                  'owner_principal_id_2'               = ''
                  'alternate_owner_principal_id_2'     = ''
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
                  'owner_sid_1'                        = ''
                  'owner_principal_id_1'               = ''
                  'alternate_owner_principal_id_1'     = ''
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
                  'owner_sid_2'                        = $row['owner_sid']
                  'owner_principal_id_2'               = $row['owner_principal_id']
                  'alternate_owner_principal_id_2'     = $row['alternate_owner_principal_id']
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

} # function Compare-DatabasePermissions
