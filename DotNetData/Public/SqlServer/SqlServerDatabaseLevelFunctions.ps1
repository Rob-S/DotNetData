<# DotNetData/Public/SQLServer/SqlServerDatabaseLevelFunctions.ps1
#>


[int] $Script:DefaultCommandTimeout = 30
[int] $Script:LongCommandTimeout = 600


<# Database Certificates - Server-Level Certificates in [master] Database
#>

function New-DataAdapterForDatabaseCertificates {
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
# [tenant_id] added in SQL Server 2022, Major version 16
               [int] $majorVersion = ([version] $conn.ServerVersion).Major
               if ($majorVersion -lt 16) {
                  New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount -Query @'
select cast(ServerProperty(N'ServerName') as nvarchar(128)) [ServerName],
   case
      when db_id() <= 4 then N'S ' + str(db_id(), 1)
      else N'U ' + lower(db_name())
   end [lower_database_type_and_id_or_name],
   db_name() [database_name],
   lower(sc.[name]) [lower_certificate_name],
   sc.[name] [certificate_name],
   sc.[certificate_id],
   sc.[principal_id],
   sc.[pvt_key_encryption_type],
   sc.[pvt_key_encryption_type_desc],
   sc.[is_active_for_begin_dialog],
   sc.[issuer_name],
   sc.[cert_serial_number],
   CONVERT(nvarchar(200), sc.[sid], 1) [sid],
   sc.[string_sid],
   sc.[subject],
   sc.[expiry_date],
   sc.[start_date],
   CONVERT(nvarchar(200), sc.[thumbprint], 1) [thumbprint],
   sc.[attested_by],
   sc.[pvt_key_last_backup_date],
   sc.[key_length],
   dp.[name] [owner_database_principal_name],
   dp.[principal_id] [owner_database_principal_principal_id],
   dp.[type] [owner_database_principal_type],
   dp.[type_desc] [owner_database_principal_type_desc],
   dp.[default_schema_name] [owner_database_principal_default_schema_name],
   dp.[create_date] [owner_database_principal_create_date],
   dp.[modify_date] [owner_database_principal_modify_date],
   dp.[owning_principal_id] [owner_database_principal_owning_principal_id],
   CONVERT(nvarchar(200), dp.[sid], 1) [owner_database_principal_sid],
   dp.[is_fixed_role] [owner_database_principal_is_fixed_role],
   dp.[authentication_type] [owner_database_principal_authentication_type],
   dp.[authentication_type_desc] [owner_database_principal_authentication_type_desc],
   dp.[default_language_name] [owner_database_principal_default_language_name],
   dp.[default_language_lcid] [owner_default_language_lcid],
   dp.[allow_encrypted_value_modifications] [owner_allow_encrypted_value_modifications],
   NULL [owner_database_principal_tenant_id],
   sp.[name] [owner_server_principal_name],
   sp.[principal_id] [owner_server_principal_principal_id],
   CONVERT(nvarchar(200), sp.[sid], 1) [owner_server_principal_sid],
   sp.[type] [owner_server_principal_type],
   sp.[type_desc] [owner_server_principal_type_desc],
   sp.[is_disabled] [owner_is_disabled],
   sp.[create_date] [owner_server_principal_create_date],
   sp.[modify_date] [owner_server_principal_modify_date],
   sp.[default_database_name] [owner_default_database_name],
   sp.[default_language_name] [owner_server_principal_default_language_name],
   sp.[credential_id] [owner_server_principal_credential_id],
   sp.[owning_principal_id] [owner_server_principal_owning_principal_id],
   sp.[is_fixed_role] [owner_server_principal_is_fixed_role],
   NULL [owner_server_principal_tenant_id]
from [sys].[certificates] sc
left outer join [sys].[database_principals] dp
on dp.[principal_id] = sc.[principal_id]
left outer join [sys].[server_principals] sp
on sp.[sid] = dp.[sid]
   or sp.[name] = dp.[name]
order by lower(sc.[name]) collate Latin1_General_BIN asc;
'@
               } # if ($majorVersion -lt 16)
               else { # $majorVersion -ge 16
                  New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount -Query @'
select cast(ServerProperty(N'ServerName') as nvarchar(128)) [ServerName],
   case
      when db_id() <= 4 then N'S ' + str(db_id(), 1)
      else N'U ' + lower(db_name())
   end [lower_database_type_and_id_or_name],
   db_name() [database_name],
   lower(sc.[name]) [lower_certificate_name],
   sc.[name] [certificate_name],
   sc.[certificate_id],
   sc.[principal_id],
   sc.[pvt_key_encryption_type],
   sc.[pvt_key_encryption_type_desc],
   sc.[is_active_for_begin_dialog],
   sc.[issuer_name],
   sc.[cert_serial_number],
   CONVERT(nvarchar(200), sc.[sid], 1) [sid],
   sc.[string_sid],
   sc.[subject],
   sc.[expiry_date],
   sc.[start_date],
   CONVERT(nvarchar(200), sc.[thumbprint], 1) [thumbprint],
   sc.[attested_by],
   sc.[pvt_key_last_backup_date],
   sc.[key_length],
   dp.[name] [owner_database_principal_name],
   dp.[principal_id] [owner_database_principal_principal_id],
   dp.[type] [owner_database_principal_type],
   dp.[type_desc] [owner_database_principal_type_desc],
   dp.[default_schema_name] [owner_database_principal_default_schema_name],
   dp.[create_date] [owner_database_principal_create_date],
   dp.[modify_date] [owner_database_principal_modify_date],
   dp.[owning_principal_id] [owner_database_principal_owning_principal_id],
   CONVERT(nvarchar(200), dp.[sid], 1) [owner_database_principal_sid],
   dp.[is_fixed_role] [owner_database_principal_is_fixed_role],
   dp.[authentication_type] [owner_database_principal_authentication_type],
   dp.[authentication_type_desc] [owner_database_principal_authentication_type_desc],
   dp.[default_language_name] [owner_database_principal_default_language_name],
   dp.[default_language_lcid] [owner_default_language_lcid],
   dp.[allow_encrypted_value_modifications] [owner_allow_encrypted_value_modifications],
   dp.[tenant_id] [owner_database_principal_tenant_id],
   sp.[name] [owner_server_principal_name],
   sp.[principal_id] [owner_server_principal_principal_id],
   CONVERT(nvarchar(200), sp.[sid], 1) [owner_server_principal_sid],
   sp.[type] [owner_server_principal_type],
   sp.[type_desc] [owner_server_principal_type_desc],
   sp.[is_disabled] [owner_is_disabled],
   sp.[create_date] [owner_server_principal_create_date],
   sp.[modify_date] [owner_server_principal_modify_date],
   sp.[default_database_name] [owner_default_database_name],
   sp.[default_language_name] [owner_server_principal_default_language_name],
   sp.[credential_id] [owner_server_principal_credential_id],
   sp.[owning_principal_id] [owner_server_principal_owning_principal_id],
   sp.[is_fixed_role] [owner_server_principal_is_fixed_role],
   sp.[tenant_id] [owner_server_principal_tenant_id]
from [sys].[certificates] sc
left outer join [sys].[database_principals] dp
on dp.[principal_id] = sc.[principal_id]
left outer join [sys].[server_principals] sp
on sp.[sid] = dp.[sid]
   or sp.[name] = dp.[name]
order by lower(sc.[name]) collate Latin1_General_BIN asc;
'@
               } # else ($majorVersion -ge 16)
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
         [string[]] $matchColumns = 'lower_database_type_and_id_or_name', 'lower_certificate_name'
         [string[]] $compareColumns = 'pvt_key_encryption_type', 'pvt_key_encryption_type_desc', 'is_active_for_begin_dialog', 'issuer_name', 'cert_serial_number', 'subject', 'expiry_date', 'start_date', 'thumbprint', 'attested_by', 'pvt_key_last_backup_date', 'key_length', 'owner_database_principal_name', 'owner_database_principal_type', 'owner_database_principal_type_desc', 'owner_database_principal_default_schema_name', 'owner_database_principal_is_fixed_role', 'owner_database_principal_authentication_type', 'owner_database_principal_authentication_type_desc', 'owner_database_principal_default_language_name', 'owner_default_language_lcid', 'owner_allow_encrypted_value_modifications', 'owner_database_principal_tenant_id', 'owner_server_principal_name', 'owner_server_principal_type', 'owner_server_principal_type_desc', 'owner_is_disabled', 'owner_default_database_name', 'owner_server_principal_default_language_name', 'owner_server_principal_owning_principal_id', 'owner_server_principal_is_fixed_role', 'owner_server_principal_tenant_id'
         return $dataAdapterList, $sqlStatementLocation, $matchColumns, $compareColumns
      }
      else {
         return $dataAdapterList, $sqlStatementLocation
      }

   } # End

} # function New-DataAdapterForDatabaseCertificates


function Compare-SQLServerDatabaseCertificates {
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

      [Data.Common.DbDataAdapter[]] $dataAdapters, [Management.Automation.CallStackFrame] $sqlStatementLocation, [string[]] $matchColumns, [string[]] $compareColumns = New-DataAdapterForDatabaseCertificates -Connection $dbConnList -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount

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
               'MatchStatus'                                         = $match
               'Server_1'                                            = $servers[0]
               'ServerName_1'                                        = $row1['ServerName']
               'database_name_1'                                     = $row1['database_name']
               'certificate_name_1'                                  = $row1['certificate_name']
               'certificate_id_1'                                    = $row1['certificate_id']
               'principal_id_1'                                      = $row1['principal_id']
               'pvt_key_encryption_type_1'                           = $row1['pvt_key_encryption_type']
               'pvt_key_encryption_type_desc_1'                      = $row1['pvt_key_encryption_type_desc']
               'is_active_for_begin_dialog_1'                        = $row1['is_active_for_begin_dialog']
               'issuer_name_1'                                       = $row1['issuer_name']
               'cert_serial_number_1'                                = $row1['cert_serial_number']
               'sid_1'                                               = $row1['sid']
               'string_sid_1'                                        = $row1['string_sid']
               'subject_1'                                           = $row1['subject']
               'expiry_date_1'                                       = $row1['expiry_date']
               'start_date_1'                                        = $row1['start_date']
               'thumbprint_1'                                        = $row1['thumbprint']
               'attested_by_1'                                       = $row1['attested_by']
               'pvt_key_last_backup_date_1'                          = $row1['pvt_key_last_backup_date']
               'key_length_1'                                        = $row1['key_length']
               'owner_database_principal_name_1'                     = $row1['owner_database_principal_name']
               'owner_database_principal_principal_id_1'             = $row1['owner_database_principal_principal_id']
               'owner_database_principal_type_1'                     = $row1['owner_database_principal_type']
               'owner_database_principal_type_desc_1'                = $row1['owner_database_principal_type_desc']
               'owner_database_principal_default_schema_name_1'      = $row1['owner_database_principal_default_schema_name']
               'owner_database_principal_create_date_1'              = $row1['owner_database_principal_create_date']
               'owner_database_principal_modify_date_1'              = $row1['owner_database_principal_modify_date']
               'owner_database_principal_owning_principal_id_1'      = $row1['owner_database_principal_owning_principal_id']
               'owner_database_principal_sid_1'                      = $row1['owner_database_principal_sid']
               'owner_database_principal_is_fixed_role_1'            = $row1['owner_database_principal_is_fixed_role']
               'owner_database_principal_authentication_type_1'      = $row1['owner_database_principal_authentication_type']
               'owner_database_principal_authentication_type_desc_1' = $row1['owner_database_principal_authentication_type_desc']
               'owner_database_principal_default_language_name_1'    = $row1['owner_database_principal_default_language_name']
               'owner_default_language_lcid_1'                       = $row1['owner_default_language_lcid']
               'owner_allow_encrypted_value_modifications_1'         = $row1['owner_allow_encrypted_value_modifications']
               'owner_database_principal_tenant_id_1'                = $row1['owner_database_principal_tenant_id']
               'owner_server_principal_name_1'                       = $row1['owner_server_principal_name']
               'owner_server_principal_principal_id_1'               = $row1['owner_server_principal_principal_id']
               'owner_server_principal_sid_1'                        = $row1['owner_server_principal_sid']
               'owner_server_principal_type_1'                       = $row1['owner_server_principal_type']
               'owner_server_principal_type_desc_1'                  = $row1['owner_server_principal_type_desc']
               'owner_is_disabled_1'                                 = $row1['owner_is_disabled']
               'owner_server_principal_create_date_1'                = $row1['owner_server_principal_create_date']
               'owner_server_principal_modify_date_1'                = $row1['owner_server_principal_modify_date']
               'owner_default_database_name_1'                       = $row1['owner_default_database_name']
               'owner_server_principal_default_language_name_1'      = $row1['owner_server_principal_default_language_name']
               'owner_server_principal_credential_id_1'              = $row1['owner_server_principal_credential_id']
               'owner_server_principal_owning_principal_id_1'        = $row1['owner_server_principal_owning_principal_id']
               'owner_server_principal_is_fixed_role_1'              = $row1['owner_server_principal_is_fixed_role']
               'owner_server_principal_tenant_id_1'                  = $row1['owner_server_principal_tenant_id']
               'database_name_2'                                     = $row2['database_name']
               'certificate_name_2'                                  = $row2['certificate_name']
               'certificate_id_2'                                    = $row2['certificate_id']
               'principal_id_2'                                      = $row2['principal_id']
               'pvt_key_encryption_type_2'                           = $row2['pvt_key_encryption_type']
               'pvt_key_encryption_type_desc_2'                      = $row2['pvt_key_encryption_type_desc']
               'is_active_for_begin_dialog_2'                        = $row2['is_active_for_begin_dialog']
               'issuer_name_2'                                       = $row2['issuer_name']
               'cert_serial_number_2'                                = $row2['cert_serial_number']
               'sid_2'                                               = $row2['sid']
               'string_sid_2'                                        = $row2['string_sid']
               'subject_2'                                           = $row2['subject']
               'expiry_date_2'                                       = $row2['expiry_date']
               'start_date_2'                                        = $row2['start_date']
               'thumbprint_2'                                        = $row2['thumbprint']
               'attested_by_2'                                       = $row2['attested_by']
               'pvt_key_last_backup_date_2'                          = $row2['pvt_key_last_backup_date']
               'key_length_2'                                        = $row2['key_length']
               'owner_database_principal_name_2'                     = $row2['owner_database_principal_name']
               'owner_database_principal_principal_id_2'             = $row2['owner_database_principal_principal_id']
               'owner_database_principal_type_2'                     = $row2['owner_database_principal_type']
               'owner_database_principal_type_desc_2'                = $row2['owner_database_principal_type_desc']
               'owner_database_principal_default_schema_name_2'      = $row2['owner_database_principal_default_schema_name']
               'owner_database_principal_create_date_2'              = $row2['owner_database_principal_create_date']
               'owner_database_principal_modify_date_2'              = $row2['owner_database_principal_modify_date']
               'owner_database_principal_owning_principal_id_2'      = $row2['owner_database_principal_owning_principal_id']
               'owner_database_principal_sid_2'                      = $row2['owner_database_principal_sid']
               'owner_database_principal_is_fixed_role_2'            = $row2['owner_database_principal_is_fixed_role']
               'owner_database_principal_authentication_type_2'      = $row2['owner_database_principal_authentication_type']
               'owner_database_principal_authentication_type_desc_2' = $row2['owner_database_principal_authentication_type_desc']
               'owner_database_principal_default_language_name_2'    = $row2['owner_database_principal_default_language_name']
               'owner_default_language_lcid_2'                       = $row2['owner_default_language_lcid']
               'owner_allow_encrypted_value_modifications_2'         = $row2['owner_allow_encrypted_value_modifications']
               'owner_database_principal_tenant_id_2'                = $row2['owner_database_principal_tenant_id']
               'owner_server_principal_name_2'                       = $row2['owner_server_principal_name']
               'owner_server_principal_principal_id_2'               = $row2['owner_server_principal_principal_id']
               'owner_server_principal_sid_2'                        = $row2['owner_server_principal_sid']
               'owner_server_principal_type_2'                       = $row2['owner_server_principal_type']
               'owner_server_principal_type_desc_2'                  = $row2['owner_server_principal_type_desc']
               'owner_is_disabled_2'                                 = $row2['owner_is_disabled']
               'owner_server_principal_create_date_2'                = $row2['owner_server_principal_create_date']
               'owner_server_principal_modify_date_2'                = $row2['owner_server_principal_modify_date']
               'owner_default_database_name_2'                       = $row2['owner_default_database_name']
               'owner_server_principal_default_language_name_2'      = $row2['owner_server_principal_default_language_name']
               'owner_server_principal_credential_id_2'              = $row2['owner_server_principal_credential_id']
               'owner_server_principal_owning_principal_id_2'        = $row2['owner_server_principal_owning_principal_id']
               'owner_server_principal_is_fixed_role_2'              = $row2['owner_server_principal_is_fixed_role']
               'owner_server_principal_tenant_id_2'                  = $row2['owner_server_principal_tenant_id']
               'ServerName_2'                                        = $row2['ServerName']
               'Server_2'                                            = $servers[1]
               'Comparison'                                          = $comparison
            })
            $objList.Add($obj)
         } `
         -WhenNotMatched {
            param([int] $which, [Data.DataRow] $row)
            if ($which -eq 1) {
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                                         = 'Extra / Missing'
                  'Server_1'                                            = $servers[0]
                  'ServerName_1'                                        = $row['ServerName']
                  'database_name_1'                                     = $row['database_name']
                  'certificate_name_1'                                  = $row['certificate_name']
                  'certificate_id_1'                                    = $row['certificate_id']
                  'principal_id_1'                                      = $row['principal_id']
                  'pvt_key_encryption_type_1'                           = $row['pvt_key_encryption_type']
                  'pvt_key_encryption_type_desc_1'                      = $row['pvt_key_encryption_type_desc']
                  'is_active_for_begin_dialog_1'                        = $row['is_active_for_begin_dialog']
                  'issuer_name_1'                                       = $row['issuer_name']
                  'cert_serial_number_1'                                = $row['cert_serial_number']
                  'sid_1'                                               = $row['sid']
                  'string_sid_1'                                        = $row['string_sid']
                  'subject_1'                                           = $row['subject']
                  'expiry_date_1'                                       = $row['expiry_date']
                  'start_date_1'                                        = $row['start_date']
                  'thumbprint_1'                                        = $row['thumbprint']
                  'attested_by_1'                                       = $row['attested_by']
                  'pvt_key_last_backup_date_1'                          = $row['pvt_key_last_backup_date']
                  'key_length_1'                                        = $row['key_length']
                  'owner_database_principal_name_1'                     = $row['owner_database_principal_name']
                  'owner_database_principal_principal_id_1'             = $row['owner_database_principal_principal_id']
                  'owner_database_principal_type_1'                     = $row['owner_database_principal_type']
                  'owner_database_principal_type_desc_1'                = $row['owner_database_principal_type_desc']
                  'owner_database_principal_default_schema_name_1'      = $row['owner_database_principal_default_schema_name']
                  'owner_database_principal_create_date_1'              = $row['owner_database_principal_create_date']
                  'owner_database_principal_modify_date_1'              = $row['owner_database_principal_modify_date']
                  'owner_database_principal_owning_principal_id_1'      = $row['owner_database_principal_owning_principal_id']
                  'owner_database_principal_sid_1'                      = $row['owner_database_principal_sid']
                  'owner_database_principal_is_fixed_role_1'            = $row['owner_database_principal_is_fixed_role']
                  'owner_database_principal_authentication_type_1'      = $row['owner_database_principal_authentication_type']
                  'owner_database_principal_authentication_type_desc_1' = $row['owner_database_principal_authentication_type_desc']
                  'owner_database_principal_default_language_name_1'    = $row['owner_database_principal_default_language_name']
                  'owner_default_language_lcid_1'                       = $row['owner_default_language_lcid']
                  'owner_allow_encrypted_value_modifications_1'         = $row['owner_allow_encrypted_value_modifications']
                  'owner_database_principal_tenant_id_1'                = $row['owner_database_principal_tenant_id']
                  'owner_server_principal_name_1'                       = $row['owner_server_principal_name']
                  'owner_server_principal_principal_id_1'               = $row['owner_server_principal_principal_id']
                  'owner_server_principal_sid_1'                        = $row['owner_server_principal_sid']
                  'owner_server_principal_type_1'                       = $row['owner_server_principal_type']
                  'owner_server_principal_type_desc_1'                  = $row['owner_server_principal_type_desc']
                  'owner_is_disabled_1'                                 = $row['owner_is_disabled']
                  'owner_server_principal_create_date_1'                = $row['owner_server_principal_create_date']
                  'owner_server_principal_modify_date_1'                = $row['owner_server_principal_modify_date']
                  'owner_default_database_name_1'                       = $row['owner_default_database_name']
                  'owner_server_principal_default_language_name_1'      = $row['owner_server_principal_default_language_name']
                  'owner_server_principal_credential_id_1'              = $row['owner_server_principal_credential_id']
                  'owner_server_principal_owning_principal_id_1'        = $row['owner_server_principal_owning_principal_id']
                  'owner_server_principal_is_fixed_role_1'              = $row['owner_server_principal_is_fixed_role']
                  'owner_server_principal_tenant_id_1'                  = $row['owner_server_principal_tenant_id']
                  'database_name_2'                                     = ''
                  'certificate_name_2'                                  = ''
                  'certificate_id_2'                                    = ''
                  'principal_id_2'                                      = ''
                  'pvt_key_encryption_type_2'                           = ''
                  'pvt_key_encryption_type_desc_2'                      = ''
                  'is_active_for_begin_dialog_2'                        = ''
                  'issuer_name_2'                                       = ''
                  'cert_serial_number_2'                                = ''
                  'sid_2'                                               = ''
                  'string_sid_2'                                        = ''
                  'subject_2'                                           = ''
                  'expiry_date_2'                                       = ''
                  'start_date_2'                                        = ''
                  'thumbprint_2'                                        = ''
                  'attested_by_2'                                       = ''
                  'pvt_key_last_backup_date_2'                          = ''
                  'key_length_2'                                        = ''
                  'owner_database_principal_name_2'                     = ''
                  'owner_database_principal_principal_id_2'             = ''
                  'owner_database_principal_type_2'                     = ''
                  'owner_database_principal_type_desc_2'                = ''
                  'owner_database_principal_default_schema_name_2'      = ''
                  'owner_database_principal_create_date_2'              = ''
                  'owner_database_principal_modify_date_2'              = ''
                  'owner_database_principal_owning_principal_id_2'      = ''
                  'owner_database_principal_sid_2'                      = ''
                  'owner_database_principal_is_fixed_role_2'            = ''
                  'owner_database_principal_authentication_type_2'      = ''
                  'owner_database_principal_authentication_type_desc_2' = ''
                  'owner_database_principal_default_language_name_2'    = ''
                  'owner_default_language_lcid_2'                       = ''
                  'owner_allow_encrypted_value_modifications_2'         = ''
                  'owner_database_principal_tenant_id_2'                = ''
                  'owner_server_principal_name_2'                       = ''
                  'owner_server_principal_principal_id_2'               = ''
                  'owner_server_principal_sid_2'                        = ''
                  'owner_server_principal_type_2'                       = ''
                  'owner_server_principal_type_desc_2'                  = ''
                  'owner_is_disabled_2'                                 = ''
                  'owner_server_principal_create_date_2'                = ''
                  'owner_server_principal_modify_date_2'                = ''
                  'owner_default_database_name_2'                       = ''
                  'owner_server_principal_default_language_name_2'      = ''
                  'owner_server_principal_credential_id_2'              = ''
                  'owner_server_principal_owning_principal_id_2'        = ''
                  'owner_server_principal_is_fixed_role_2'              = ''
                  'owner_server_principal_tenant_id_2'                  = ''
                  'ServerName_2'                                        = ''
                  'Server_2'                                            = $servers[1]
                  'Comparison'                                          = ''
               })
            }
            else { # $which -eq 2
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                                         = 'Missing / Extra'
                  'Server_1'                                            = $servers[0]
                  'ServerName_1'                                        = ''
                  'database_name_1'                                     = ''
                  'certificate_name_1'                                  = ''
                  'certificate_id_1'                                    = ''
                  'principal_id_1'                                      = ''
                  'pvt_key_encryption_type_1'                           = ''
                  'pvt_key_encryption_type_desc_1'                      = ''
                  'is_active_for_begin_dialog_1'                        = ''
                  'issuer_name_1'                                       = ''
                  'cert_serial_number_1'                                = ''
                  'sid_1'                                               = ''
                  'string_sid_1'                                        = ''
                  'subject_1'                                           = ''
                  'expiry_date_1'                                       = ''
                  'start_date_1'                                        = ''
                  'thumbprint_1'                                        = ''
                  'attested_by_1'                                       = ''
                  'pvt_key_last_backup_date_1'                          = ''
                  'key_length_1'                                        = ''
                  'owner_database_principal_name_1'                     = ''
                  'owner_database_principal_principal_id_1'             = ''
                  'owner_database_principal_type_1'                     = ''
                  'owner_database_principal_type_desc_1'                = ''
                  'owner_database_principal_default_schema_name_1'      = ''
                  'owner_database_principal_create_date_1'              = ''
                  'owner_database_principal_modify_date_1'              = ''
                  'owner_database_principal_owning_principal_id_1'      = ''
                  'owner_database_principal_sid_1'                      = ''
                  'owner_database_principal_is_fixed_role_1'            = ''
                  'owner_database_principal_authentication_type_1'      = ''
                  'owner_database_principal_authentication_type_desc_1' = ''
                  'owner_database_principal_default_language_name_1'    = ''
                  'owner_default_language_lcid_1'                       = ''
                  'owner_allow_encrypted_value_modifications_1'         = ''
                  'owner_database_principal_tenant_id_1'                = ''
                  'owner_server_principal_name_1'                       = ''
                  'owner_server_principal_principal_id_1'               = ''
                  'owner_server_principal_sid_1'                        = ''
                  'owner_server_principal_type_1'                       = ''
                  'owner_server_principal_type_desc_1'                  = ''
                  'owner_is_disabled_1'                                 = ''
                  'owner_server_principal_create_date_1'                = ''
                  'owner_server_principal_modify_date_1'                = ''
                  'owner_default_database_name_1'                       = ''
                  'owner_server_principal_default_language_name_1'      = ''
                  'owner_server_principal_credential_id_1'              = ''
                  'owner_server_principal_owning_principal_id_1'        = ''
                  'owner_server_principal_is_fixed_role_1'              = ''
                  'owner_server_principal_tenant_id_1'                  = ''
                  'database_name_2'                                     = $row['database_name']
                  'certificate_name_2'                                  = $row['certificate_name']
                  'certificate_id_2'                                    = $row['certificate_id']
                  'principal_id_2'                                      = $row['principal_id']
                  'pvt_key_encryption_type_2'                           = $row['pvt_key_encryption_type']
                  'pvt_key_encryption_type_desc_2'                      = $row['pvt_key_encryption_type_desc']
                  'is_active_for_begin_dialog_2'                        = $row['is_active_for_begin_dialog']
                  'issuer_name_2'                                       = $row['issuer_name']
                  'cert_serial_number_2'                                = $row['cert_serial_number']
                  'sid_2'                                               = $row['sid']
                  'string_sid_2'                                        = $row['string_sid']
                  'subject_2'                                           = $row['subject']
                  'expiry_date_2'                                       = $row['expiry_date']
                  'start_date_2'                                        = $row['start_date']
                  'thumbprint_2'                                        = $row['thumbprint']
                  'attested_by_2'                                       = $row['attested_by']
                  'pvt_key_last_backup_date_2'                          = $row['pvt_key_last_backup_date']
                  'key_length_2'                                        = $row['key_length']
                  'owner_database_principal_name_2'                     = $row['owner_database_principal_name']
                  'owner_database_principal_principal_id_2'             = $row['owner_database_principal_principal_id']
                  'owner_database_principal_type_2'                     = $row['owner_database_principal_type']
                  'owner_database_principal_type_desc_2'                = $row['owner_database_principal_type_desc']
                  'owner_database_principal_default_schema_name_2'      = $row['owner_database_principal_default_schema_name']
                  'owner_database_principal_create_date_2'              = $row['owner_database_principal_create_date']
                  'owner_database_principal_modify_date_2'              = $row['owner_database_principal_modify_date']
                  'owner_database_principal_owning_principal_id_2'      = $row['owner_database_principal_owning_principal_id']
                  'owner_database_principal_sid_2'                      = $row['owner_database_principal_sid']
                  'owner_database_principal_is_fixed_role_2'            = $row['owner_database_principal_is_fixed_role']
                  'owner_database_principal_authentication_type_2'      = $row['owner_database_principal_authentication_type']
                  'owner_database_principal_authentication_type_desc_2' = $row['owner_database_principal_authentication_type_desc']
                  'owner_database_principal_default_language_name_2'    = $row['owner_database_principal_default_language_name']
                  'owner_default_language_lcid_2'                       = $row['owner_default_language_lcid']
                  'owner_allow_encrypted_value_modifications_2'         = $row['owner_allow_encrypted_value_modifications']
                  'owner_database_principal_tenant_id_2'                = $row['owner_database_principal_tenant_id']
                  'owner_server_principal_name_2'                       = $row['owner_server_principal_name']
                  'owner_server_principal_principal_id_2'               = $row['owner_server_principal_principal_id']
                  'owner_server_principal_sid_2'                        = $row['owner_server_principal_sid']
                  'owner_server_principal_type_2'                       = $row['owner_server_principal_type']
                  'owner_server_principal_type_desc_2'                  = $row['owner_server_principal_type_desc']
                  'owner_is_disabled_2'                                 = $row['owner_is_disabled']
                  'owner_server_principal_create_date_2'                = $row['owner_server_principal_create_date']
                  'owner_server_principal_modify_date_2'                = $row['owner_server_principal_modify_date']
                  'owner_default_database_name_2'                       = $row['owner_default_database_name']
                  'owner_server_principal_default_language_name_2'      = $row['owner_server_principal_default_language_name']
                  'owner_server_principal_credential_id_2'              = $row['owner_server_principal_credential_id']
                  'owner_server_principal_owning_principal_id_2'        = $row['owner_server_principal_owning_principal_id']
                  'owner_server_principal_is_fixed_role_2'              = $row['owner_server_principal_is_fixed_role']
                  'owner_server_principal_tenant_id_2'                  = $row['owner_server_principal_tenant_id']
                  'ServerName_2'                                        = $row['ServerName']
                  'Server_2'                                            = $servers[1]
                  'Comparison'                                          = ''
               })
            }
            $objList.Add($obj)
         } # -WhenNotMatched

      $dataAdapters | % {
         $_.Dispose()
      }

      return $objList

   } # End

} # function Compare-SQLServerDatabaseCertificates


<# SQL Server Database Assemblies
#>


function New-DataAdapterForSQLServerDatabaseAssemblies {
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
# [sys].[trusted_assemblies] is server level, added in SQL Server 2017, Major version 14; [sys].[assemblies] is per database
               [int] $majorVersion = ([version] $conn.ServerVersion).Major
               if ($majorVersion -lt 14) {
                  New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount -Query @'
select cast(ServerProperty('ServerName') as nvarchar(128)) [ServerName],
   case
      when db_id() <= 4 then N'S ' + str(db_id(), 1)
      else N'U ' + lower(db_name())
   end [lower_database_type_and_id_or_name],
   db_name() [database_name],
   lower(sa.[name]) [lower_assembly_name],
   sa.[name] [assembly_name],
   sa.[principal_id],
   sa.[assembly_id],
   sa.[clr_name] [clr_full_desc],
   LTRIM(RTRIM(x.value('/x[1]', 'nvarchar(4000)'))) AS [clr_name],
   STUFF(LTRIM(RTRIM(x.value('/x[2]', 'nvarchar(4000)'))), 1, CHARINDEX('=', LTRIM(RTRIM(x.value('/x[2]', 'nvarchar(4000)')))), '') AS [clr_version],
   STUFF(LTRIM(RTRIM(x.value('/x[3]', 'nvarchar(4000)'))), 1, CHARINDEX('=', LTRIM(RTRIM(x.value('/x[3]', 'nvarchar(4000)')))), '') AS [clr_culture],
   STUFF(LTRIM(RTRIM(x.value('/x[4]', 'nvarchar(4000)'))), 1, CHARINDEX('=', LTRIM(RTRIM(x.value('/x[4]', 'nvarchar(4000)')))), '') AS [clr_public_key_token],
   STUFF(LTRIM(RTRIM(x.value('/x[5]', 'nvarchar(4000)'))), 1, CHARINDEX('=', LTRIM(RTRIM(x.value('/x[5]', 'nvarchar(4000)')))), '') AS [clr_processor_architecture],
   sa.[permission_set],
   sa.[permission_set_desc],
   sa.[is_visible],
   sa.[create_date],
   sa.[modify_date],
   sa.[is_user_defined],
   NULL [is_trusted],
   NULL [hash],
   NULL [description],
   NULL [trusted_create_date],
   NULL [trusted_created_by],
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
from [sys].[assemblies] sa
CROSS APPLY (
    SELECT CAST('<x>' + REPLACE((SELECT sa.[clr_name] AS [*] FOR XML PATH('')), ',', '</x><x>') + '</x>' AS XML)
) t(x)
left outer join [sys].[database_principals] dp
on dp.[principal_id] = sa.[principal_id]
left outer join [sys].[server_principals] sp
on sp.[sid] = dp.[sid]
   or sp.[name] = dp.[name]
order by sa.[is_user_defined] asc,
   lower(db_name()) collate Latin1_General_BIN asc,
   lower(sa.[name]) asc;
'@
               } # if ($majorVersion -lt 14)
               else { # $majorVersion -ge 14
                  New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount -Query @'
select cast(ServerProperty('ServerName') as nvarchar(128)) [ServerName],
   case
      when db_id() <= 4 then N'S ' + str(db_id(), 1)
      else N'U ' + lower(db_name())
   end [lower_database_type_and_id_or_name],
   db_name() [database_name],
   lower(sa.[name]) [lower_assembly_name],
   sa.[name] [assembly_name],
   sa.[principal_id],
   sa.[assembly_id],
   sa.[clr_name] [clr_full_desc],
   LTRIM(RTRIM(x.value('/x[1]', 'nvarchar(4000)'))) AS [clr_name],
   STUFF(LTRIM(RTRIM(x.value('/x[2]', 'nvarchar(4000)'))), 1, CHARINDEX('=', LTRIM(RTRIM(x.value('/x[2]', 'nvarchar(4000)')))), '') AS [clr_version],
   STUFF(LTRIM(RTRIM(x.value('/x[3]', 'nvarchar(4000)'))), 1, CHARINDEX('=', LTRIM(RTRIM(x.value('/x[3]', 'nvarchar(4000)')))), '') AS [clr_culture],
   STUFF(LTRIM(RTRIM(x.value('/x[4]', 'nvarchar(4000)'))), 1, CHARINDEX('=', LTRIM(RTRIM(x.value('/x[4]', 'nvarchar(4000)')))), '') AS [clr_public_key_token],
   STUFF(LTRIM(RTRIM(x.value('/x[5]', 'nvarchar(4000)'))), 1, CHARINDEX('=', LTRIM(RTRIM(x.value('/x[5]', 'nvarchar(4000)')))), '') AS [clr_processor_architecture],
   sa.[permission_set],
   sa.[permission_set_desc],
   sa.[is_visible],
   sa.[create_date],
   sa.[modify_date],
   sa.[is_user_defined],
   case
      when sta.[description] is null then 'N'
      else 'Y'
   end [is_trusted],
   CONVERT(varchar(130), sta.[hash], 1) [hash],
   sta.[description],
   sta.[create_date] [trusted_create_date],
   sta.[created_by] [trusted_created_by],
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
from [sys].[assemblies] sa
CROSS APPLY (
    SELECT CAST('<x>' + REPLACE((SELECT sa.[clr_name] AS [*] FOR XML PATH('')), ',', '</x><x>') + '</x>' AS XML)
) t(x)
left outer join [sys].[trusted_assemblies] sta
on sta.[description] = sa.[clr_name] collate SQL_Latin1_General_CP1_CI_AS
left outer join [sys].[database_principals] dp
on dp.[principal_id] = sa.[principal_id]
left outer join [sys].[server_principals] sp
on sp.[sid] = dp.[sid]
   or sp.[name] = dp.[name]
order by sa.[is_user_defined] asc,
   lower(db_name()) collate Latin1_General_BIN asc,
   lower(sa.[name]) collate Latin1_General_BIN asc,
   CONVERT(varchar(130), sta.[hash], 1) collate Latin1_General_BIN asc;
'@
               } # else ($majorVersion -ge 14)
<# SQL Server 2022 (Compatibility Level 160+) and later
               New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount -Query @'
select cast(ServerProperty('ServerName') as nvarchar(128)) [ServerName],
   case
      when db_id() <= 4 then N'S ' + str(db_id(), 1)
      else N'U ' + lower(db_name())
   end [lower_database_type_and_id_or_name],
   db_name() [database_name],
   lower(sa.[name]) [lower_assembly_name],
   sa.[name] [assembly_name],
   sa.[principal_id],
   sa.[assembly_id],
   sa.[clr_name] [clr_full_desc],
   MAX(CASE WHEN s.ordinal = 1 THEN TRIM(s.value) END) AS [clr_name],
   MAX(CASE WHEN s.ordinal = 2 THEN SUBSTRING(TRIM(s.value), CHARINDEX('=', TRIM(s.value)) + 1, 100) END) AS [clr_version],
   MAX(CASE WHEN s.ordinal = 3 THEN SUBSTRING(TRIM(s.value), CHARINDEX('=', TRIM(s.value)) + 1, 100) END) AS [clr_culture],
   MAX(CASE WHEN s.ordinal = 4 THEN SUBSTRING(TRIM(s.value), CHARINDEX('=', TRIM(s.value)) + 1, 100) END) AS [clr_public_key_token],
   MAX(CASE WHEN s.ordinal = 5 THEN SUBSTRING(TRIM(s.value), CHARINDEX('=', TRIM(s.value)) + 1, 100) END) AS [clr_processor_architecture],
   sa.[permission_set],
   sa.[permission_set_desc],
   sa.[is_visible],
   sa.[create_date],
   sa.[modify_date],
   sa.[is_user_defined],
   case
      when sta.[description] is null then 'N'
      else 'Y'
   end [is_trusted],
   sta.[hash],
   sta.[description],
   sta.[create_date] [trusted_create_date],
   sta.[created_by] [trusted_created_by],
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
from [sys].[assemblies] sa
CROSS APPLY STRING_SPLIT(sa.clr_name, ',', 1) AS s
left outer join [sys].[trusted_assemblies] sta
on sta.[description] = sa.[clr_name]
left outer join [sys].[database_principals] dp
on dp.[principal_id] = sa.[principal_id]
left outer join [sys].[server_principals] sp
on sp.[sid] = dp.[sid]
   or sp.[name] = dp.[name]
group by 
order by sa.[is_user_defined] asc,
   lower(db_name()) collate Latin1_General_BIN asc,
   lower(sa.[name]) asc;
'@
#>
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
         [string[]] $matchColumns = , 'lower_database_type_and_id_or_name', 'is_user_defined', 'lower_assembly_name', 'hash'
         [string[]] $compareColumns = 'clr_name', 'clr_culture', 'clr_version', 'clr_public_key_token', 'clr_processor_architecture', 'permission_set', 'permission_set_desc', 'is_visible', 'is_trusted', 'description', 'trusted_created_by', 'database_principal_name', 'database_principal_type_desc', 'default_schema_name', 'database_principal_is_fixed_role', 'authentication_type_desc', 'database_principal_default_language_name', 'default_language_lcid', 'allow_encrypted_value_modifications', 'server_principal_name', 'server_principal_type_desc', 'is_disabled', 'default_database_name', 'server_principal_default_language_name', 'server_principal_is_fixed_role', 'orphan'
         return $dataAdapterList, $sqlStatementLocation, $matchColumns, $compareColumns
      }
      else {
         return $dataAdapterList, $sqlStatementLocation
      }

   } # End

} # function New-DataAdapterForSQLServerDatabaseAssemblies


function Compare-SQLServerDatabaseAssemblies {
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

      [Data.Common.DbDataAdapter[]] $dataAdapters, [Management.Automation.CallStackFrame] $sqlStatementLocation, [string[]] $matchColumns, [string[]] $compareColumns = New-DataAdapterForSQLServerDatabaseAssemblies -Connection $dbConnList -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount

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
               'MatchStatus'                                = $match
               'Server_1'                                   = $servers[0]
               'ServerName_1'                               = $row1['ServerName']
               'database_name_1'                            = $row1['database_name']
               'assembly_name_1'                            = $row1['assembly_name']
               'principal_id_1'                             = $row1['principal_id']
               'assembly_id_1'                              = $row1['assembly_id']
               'clr_full_desc_1'                            = $row1['clr_full_desc']
               'clr_name_1'                                 = $row1['clr_name']
               'clr_culture_1'                              = $row1['clr_culture']
               'clr_version_1'                              = $row1['clr_version']
               'clr_public_key_token_1'                     = $row1['clr_public_key_token']
               'clr_processor_architecture_1'               = $row1['clr_processor_architecture']
               'permission_set_1'                           = $row1['permission_set']
               'permission_set_desc_1'                      = $row1['permission_set_desc']
               'is_visible_1'                               = $row1['is_visible']
               'create_date_1'                              = $row1['create_date']
               'modify_date_1'                              = $row1['modify_date']
               'is_user_defined_1'                          = $row1['is_user_defined']
               'hash_1'                                     = $row1['hash']
               'description_1'                              = $row1['description']
               'trusted_create_date_1'                      = $row1['trusted_create_date']
               'trusted_created_by_1'                       = $row1['trusted_created_by']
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
               'assembly_name_2'                            = $row2['assembly_name']
               'principal_id_2'                             = $row2['principal_id']
               'assembly_id_2'                              = $row2['assembly_id']
               'clr_full_desc_2'                            = $row2['clr_full_desc']
               'clr_name_2'                                 = $row2['clr_name']
               'clr_culture_2'                              = $row2['clr_culture']
               'clr_version_2'                              = $row2['clr_version']
               'clr_public_key_token_2'                     = $row2['clr_public_key_token']
               'clr_processor_architecture_2'               = $row2['clr_processor_architecture']
               'permission_set_2'                           = $row2['permission_set']
               'permission_set_desc_2'                      = $row2['permission_set_desc']
               'is_visible_2'                               = $row2['is_visible']
               'create_date_2'                              = $row2['create_date']
               'modify_date_2'                              = $row2['modify_date']
               'is_user_defined_2'                          = $row2['is_user_defined']
               'hash_2'                                     = $row2['hash']
               'description_2'                              = $row2['description']
               'trusted_create_date_2'                      = $row2['trusted_create_date']
               'trusted_created_by_2'                       = $row2['trusted_created_by']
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
            })
            $objList.Add($obj)
         } `
         -WhenNotMatched {
            param([int] $which, [Data.DataRow] $row)
            if ($which -eq 1) {
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                                = 'Extra / Missing'
                  'Server_1'                                   = $servers[0]
                  'ServerName_1'                               = $row['ServerName']
                  'database_name_1'                            = $row['database_name']
                  'assembly_name_1'                            = $row['assembly_name']
                  'principal_id_1'                             = $row['principal_id']
                  'assembly_id_1'                              = $row['assembly_id']
                  'clr_full_desc_1'                            = $row['clr_full_desc']
                  'clr_name_1'                                 = $row['clr_name']
                  'clr_culture_1'                              = $row['clr_culture']
                  'clr_version_1'                              = $row['clr_version']
                  'clr_public_key_token_1'                     = $row['clr_public_key_token']
                  'clr_processor_architecture_1'               = $row['clr_processor_architecture']
                  'permission_set_1'                           = $row['permission_set']
                  'permission_set_desc_1'                      = $row['permission_set_desc']
                  'is_visible_1'                               = $row['is_visible']
                  'create_date_1'                              = $row['create_date']
                  'modify_date_1'                              = $row['modify_date']
                  'is_user_defined_1'                          = $row['is_user_defined']
                  'hash_1'                                     = $row['hash']
                  'description_1'                              = $row['description']
                  'trusted_create_date_1'                      = $row['trusted_create_date']
                  'trusted_created_by_1'                       = $row['trusted_created_by']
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
                  'assembly_name_2'                            = ''
                  'principal_id_2'                             = ''
                  'assembly_id_2'                              = ''
                  'clr_full_desc_2'                            = ''
                  'clr_name_2'                                 = ''
                  'clr_culture_2'                              = ''
                  'clr_version_2'                              = ''
                  'clr_public_key_token_2'                     = ''
                  'clr_processor_architecture_2'               = ''
                  'permission_set_2'                           = ''
                  'permission_set_desc_2'                      = ''
                  'is_visible_2'                               = ''
                  'create_date_2'                              = ''
                  'modify_date_2'                              = ''
                  'is_user_defined_2'                          = ''
                  'hash_2'                                     = ''
                  'description_2'                              = ''
                  'trusted_create_date_2'                      = ''
                  'trusted_created_by_2'                       = ''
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
               })
            }
            else { # $which -eq 2
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                                = 'Missing / Extra'
                  'Server_1'                                   = $servers[0]
                  'ServerName_1'                               = ''
                  'database_name_1'                            = ''
                  'assembly_name_1'                            = ''
                  'principal_id_1'                             = ''
                  'assembly_id_1'                              = ''
                  'clr_full_desc_1'                            = ''
                  'clr_name_1'                                 = ''
                  'clr_culture_1'                              = ''
                  'clr_version_1'                              = ''
                  'clr_public_key_token_1'                     = ''
                  'clr_processor_architecture_1'               = ''
                  'permission_set_1'                           = ''
                  'permission_set_desc_1'                      = ''
                  'is_visible_1'                               = ''
                  'create_date_1'                              = ''
                  'modify_date_1'                              = ''
                  'is_user_defined_1'                          = ''
                  'hash_1'                                     = ''
                  'description_1'                              = ''
                  'trusted_create_date_1'                      = ''
                  'trusted_created_by_1'                       = ''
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
                  'assembly_name_2'                            = $row['assembly_name']
                  'principal_id_2'                             = $row['principal_id']
                  'assembly_id_2'                              = $row['assembly_id']
                  'clr_full_desc_2'                            = $row['clr_full_desc']
                  'clr_name_2'                                 = $row['clr_name']
                  'clr_culture_2'                              = $row['clr_culture']
                  'clr_version_2'                              = $row['clr_version']
                  'clr_public_key_token_2'                     = $row['clr_public_key_token']
                  'clr_processor_architecture_2'               = $row['clr_processor_architecture']
                  'permission_set_2'                           = $row['permission_set']
                  'permission_set_desc_2'                      = $row['permission_set_desc']
                  'is_visible_2'                               = $row['is_visible']
                  'create_date_2'                              = $row['create_date']
                  'modify_date_2'                              = $row['modify_date']
                  'is_user_defined_2'                          = $row['is_user_defined']
                  'hash_2'                                     = $row['hash']
                  'description_2'                              = $row['description']
                  'trusted_create_date_2'                      = $row['trusted_create_date']
                  'trusted_created_by_2'                       = $row['trusted_created_by']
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

} # function Compare-SQLServerDatabaseAssemblies
