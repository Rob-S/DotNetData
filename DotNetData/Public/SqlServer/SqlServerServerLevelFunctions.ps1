<# DotNetData/Public/SQLServer/SQLServerServerLevelFunctions.ps1
#>


[int] $Script:DefaultCommandTimeout = 30
[int] $Script:LongCommandTimeout = 600


<# SQL Server Linked Servers
#>


function New-DataAdapterForSQLServerLinkedServers {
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

         [Management.Automation.CallStackFrame] $sqlStatementLocation = (gcs)[0]; [Data.Common.DbDataAdapter] $da = New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount -Query @'
select cast(ServerProperty('ServerName') as nvarchar(128)) [ServerName],
   ss.[server_id],
   lower(ss.[name]) [lower_name],
   ss.[name],
   ss.[product],
   ss.[provider],
   ss.[data_source],
   ss.[location],
   ss.[provider_string],
   ss.[catalog],
   ss.[connect_timeout],
   ss.[query_timeout],
   ss.[is_linked],
   ss.[is_remote_login_enabled],
   ss.[is_rpc_out_enabled],
   ss.[is_data_access_enabled],
   ss.[is_collation_compatible],
   ss.[uses_remote_collation],
   ss.[collation_name],
   ss.[lazy_schema_validation],
   ss.[is_system],
   ss.[is_publisher],
   ss.[is_subscriber],
   ss.[is_distributor],
   ss.[is_nonsql_subscriber],
   ss.[is_remote_proc_transaction_promotion_enabled],
   ss.[is_rda_server],
   ll.[uses_self_credential],
   ll.[remote_name],
   lower(sp.[name]) [lower_local_principal_name],
   sp.[name] [local_principal_name],
   sp.[type_desc] [local_principal_type_desc],
   sp.[is_disabled] [local_principal_is_disabled],
   sp.[is_fixed_role] [local_principal_is_fixed_role]
from [sys].[servers] ss
left outer join [sys].[linked_logins] ll
on ll.[server_id] = ss.[server_id]
left outer join [sys].[server_principals] sp
on sp.[principal_id] = ll.[local_principal_id]
where ss.[is_linked] != 0
order by lower(ss.[name]) collate Latin1_General_BIN asc,
   lower(sp.[name]) collate Latin1_General_BIN asc;
'@

         $dataAdapterList.Add($da)

      } # % $Connection

   } # Process

   End {

      if ($nConnections -eq 2 -and $allConnectionsAreSameType) {
         [string[]] $matchColumns = 'lower_name', 'lower_local_principal_name'
         [string[]] $compareColumns = 'product', 'provider', 'data_source', 'location', 'provider_string', 'catalog', 'connect_timeout', 'query_timeout', 'is_linked', 'is_remote_login_enabled', 'is_rpc_out_enabled', 'is_data_access_enabled', 'is_collation_compatible', 'uses_remote_collation', 'collation_name', 'lazy_schema_validation', 'is_system', 'is_publisher', 'is_subscriber', 'is_distributor', 'is_nonsql_subscriber', 'is_remote_proc_transaction_promotion_enabled', 'is_rda_server', 'uses_self_credential', 'remote_name', 'local_principal_name', 'local_principal_type_desc', 'local_principal_is_disabled', 'local_principal_is_fixed_role'
         return $dataAdapterList, $sqlStatementLocation, $matchColumns, $compareColumns
      }
      else {
         return $dataAdapterList, $sqlStatementLocation
      }

   } # End

} # function New-DataAdapterForSQLServerLinkedServers


function Compare-SQLServerLinkedServers {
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

      [Data.Common.DbDataAdapter[]] $dataAdapters, [Management.Automation.CallStackFrame] $sqlStatementLocation, [string[]] $matchColumns, [string[]] $compareColumns = New-DataAdapterForSQLServerLinkedServers -Connection $dbConnList -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount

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
               'MatchStatus'                                    = $match
               'Server_1'                                       = $servers[0]
               'ServerName_1'                                   = $row1['ServerName']
               'name_1'                                         = $row1['name']
               'product_1'                                      = $row1['product']
               'provider_1'                                     = $row1['provider']
               'data_source_1'                                  = $row1['data_source']
               'location_1'                                     = $row1['location']
               'provider_string_1'                              = $row1['provider_string']
               'catalog_1'                                      = $row1['catalog']
               'connect_timeout_1'                              = $row1['connect_timeout']
               'query_timeout_1'                                = $row1['query_timeout']
               'is_linked_1'                                    = $row1['is_linked']
               'is_remote_login_enabled_1'                      = $row1['is_remote_login_enabled']
               'is_rpc_out_enabled_1'                           = $row1['is_rpc_out_enabled']
               'is_data_access_enabled_1'                       = $row1['is_data_access_enabled']
               'is_collation_compatible_1'                      = $row1['is_collation_compatible']
               'uses_remote_collation_1'                        = $row1['uses_remote_collation']
               'collation_name_1'                               = $row1['collation_name']
               'lazy_schema_validation_1'                       = $row1['lazy_schema_validation']
               'is_system_1'                                    = $row1['is_system']
               'is_publisher_1'                                 = $row1['is_publisher']
               'is_subscriber_1'                                = $row1['is_subscriber']
               'is_distributor_1'                               = $row1['is_distributor']
               'is_nonsql_subscriber_1'                         = $row1['is_nonsql_subscriber']
               'is_remote_proc_transaction_promotion_enabled_1' = $row1['is_remote_proc_transaction_promotion_enabled']
               'is_rda_server_1'                                = $row1['is_rda_server']
               'uses_self_credential_1'                         = $row1['uses_self_credential']
               'remote_name_1'                                  = $row1['remote_name']
               'local_principal_name_1'                         = $row1['local_principal_name']
               'local_principal_type_desc_1'                    = $row1['local_principal_type_desc']
               'local_principal_is_disabled_1'                  = $row1['local_principal_is_disabled']
               'local_principal_is_fixed_role_1'                = $row1['local_principal_is_fixed_role']
               'name_2'                                         = $row2['name']
               'product_2'                                      = $row2['product']
               'provider_2'                                     = $row2['provider']
               'data_source_2'                                  = $row2['data_source']
               'location_2'                                     = $row2['location']
               'provider_string_2'                              = $row2['provider_string']
               'catalog_2'                                      = $row2['catalog']
               'connect_timeout_2'                              = $row2['connect_timeout']
               'query_timeout_2'                                = $row2['query_timeout']
               'is_linked_2'                                    = $row2['is_linked']
               'is_remote_login_enabled_2'                      = $row2['is_remote_login_enabled']
               'is_rpc_out_enabled_2'                           = $row2['is_rpc_out_enabled']
               'is_data_access_enabled_2'                       = $row2['is_data_access_enabled']
               'is_collation_compatible_2'                      = $row2['is_collation_compatible']
               'uses_remote_collation_2'                        = $row2['uses_remote_collation']
               'collation_name_2'                               = $row2['collation_name']
               'lazy_schema_validation_2'                       = $row2['lazy_schema_validation']
               'is_system_2'                                    = $row2['is_system']
               'is_publisher_2'                                 = $row2['is_publisher']
               'is_subscriber_2'                                = $row2['is_subscriber']
               'is_distributor_2'                               = $row2['is_distributor']
               'is_nonsql_subscriber_2'                         = $row2['is_nonsql_subscriber']
               'is_remote_proc_transaction_promotion_enabled_2' = $row2['is_remote_proc_transaction_promotion_enabled']
               'is_rda_server_2'                                = $row2['is_rda_server']
               'uses_self_credential_2'                         = $row2['uses_self_credential']
               'remote_name_2'                                  = $row2['remote_name']
               'local_principal_name_2'                         = $row2['local_principal_name']
               'local_principal_type_desc_2'                    = $row2['local_principal_type_desc']
               'local_principal_is_disabled_2'                  = $row2['local_principal_is_disabled']
               'local_principal_is_fixed_role_2'                = $row2['local_principal_is_fixed_role']
               'ServerName_2'                                   = $row2['ServerName']
               'Server_2'                                       = $servers[1]
               'Comparison'                                     = $comparison
            })
            $objList.Add($obj)
         } `
         -WhenNotMatched {
            param([int] $which, [Data.DataRow] $row)
            if ($which -eq 1) {
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                                    = 'Extra / Missing'
                  'Server_1'                                       = $servers[0]
                  'ServerName_1'                                   = $row1['ServerName']
                  'name_1'                                         = $row['name']
                  'product_1'                                      = $row['product']
                  'provider_1'                                     = $row['provider']
                  'data_source_1'                                  = $row['data_source']
                  'location_1'                                     = $row['location']
                  'provider_string_1'                              = $row['provider_string']
                  'catalog_1'                                      = $row['catalog']
                  'connect_timeout_1'                              = $row['connect_timeout']
                  'query_timeout_1'                                = $row['query_timeout']
                  'is_linked_1'                                    = $row['is_linked']
                  'is_remote_login_enabled_1'                      = $row['is_remote_login_enabled']
                  'is_rpc_out_enabled_1'                           = $row['is_rpc_out_enabled']
                  'is_data_access_enabled_1'                       = $row['is_data_access_enabled']
                  'is_collation_compatible_1'                      = $row['is_collation_compatible']
                  'uses_remote_collation_1'                        = $row['uses_remote_collation']
                  'collation_name_1'                               = $row['collation_name']
                  'lazy_schema_validation_1'                       = $row['lazy_schema_validation']
                  'is_system_1'                                    = $row['is_system']
                  'is_publisher_1'                                 = $row['is_publisher']
                  'is_subscriber_1'                                = $row['is_subscriber']
                  'is_distributor_1'                               = $row['is_distributor']
                  'is_nonsql_subscriber_1'                         = $row['is_nonsql_subscriber']
                  'is_remote_proc_transaction_promotion_enabled_1' = $row['is_remote_proc_transaction_promotion_enabled']
                  'is_rda_server_1'                                = $row['is_rda_server']
                  'uses_self_credential_1'                         = $row['uses_self_credential']
                  'remote_name_1'                                  = $row['remote_name']
                  'local_principal_name_1'                         = $row['local_principal_name']
                  'local_principal_type_desc_1'                    = $row['local_principal_type_desc']
                  'local_principal_is_disabled_1'                  = $row['local_principal_is_disabled']
                  'local_principal_is_fixed_role_1'                = $row['local_principal_is_fixed_role']
                  'name_2'                                         = ''
                  'product_2'                                      = ''
                  'provider_2'                                     = ''
                  'data_source_2'                                  = ''
                  'location_2'                                     = ''
                  'provider_string_2'                              = ''
                  'catalog_2'                                      = ''
                  'connect_timeout_2'                              = ''
                  'query_timeout_2'                                = ''
                  'is_linked_2'                                    = ''
                  'is_remote_login_enabled_2'                      = ''
                  'is_rpc_out_enabled_2'                           = ''
                  'is_data_access_enabled_2'                       = ''
                  'is_collation_compatible_2'                      = ''
                  'uses_remote_collation_2'                        = ''
                  'collation_name_2'                               = ''
                  'lazy_schema_validation_2'                       = ''
                  'is_system_2'                                    = ''
                  'is_publisher_2'                                 = ''
                  'is_subscriber_2'                                = ''
                  'is_distributor_2'                               = ''
                  'is_nonsql_subscriber_2'                         = ''
                  'is_remote_proc_transaction_promotion_enabled_2' = ''
                  'is_rda_server_2'                                = ''
                  'uses_self_credential_2'                         = ''
                  'remote_name_2'                                  = ''
                  'local_principal_name_2'                         = ''
                  'local_principal_type_desc_2'                    = ''
                  'local_principal_is_disabled_2'                  = ''
                  'local_principal_is_fixed_role_2'                = ''
                  'ServerName_2'                                   = ''
                  'Server_2'                                       = $servers[1]
                  'Comparison'                                     = ''
               })
            }
            else { # $which -eq 2
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                                    = 'Missing / Extra'
                  'Server_1'                                       = $servers[0]
                  'ServerName_1'                                   = ''
                  'name_1'                                         = ''
                  'product_1'                                      = ''
                  'provider_1'                                     = ''
                  'data_source_1'                                  = ''
                  'location_1'                                     = ''
                  'provider_string_1'                              = ''
                  'catalog_1'                                      = ''
                  'connect_timeout_1'                              = ''
                  'query_timeout_1'                                = ''
                  'is_linked_1'                                    = ''
                  'is_remote_login_enabled_1'                      = ''
                  'is_rpc_out_enabled_1'                           = ''
                  'is_data_access_enabled_1'                       = ''
                  'is_collation_compatible_1'                      = ''
                  'uses_remote_collation_1'                        = ''
                  'collation_name_1'                               = ''
                  'lazy_schema_validation_1'                       = ''
                  'is_system_1'                                    = ''
                  'is_publisher_1'                                 = ''
                  'is_subscriber_1'                                = ''
                  'is_distributor_1'                               = ''
                  'is_nonsql_subscriber_1'                         = ''
                  'is_remote_proc_transaction_promotion_enabled_1' = ''
                  'is_rda_server_1'                                = ''
                  'uses_self_credential_1'                         = ''
                  'remote_name_1'                                  = ''
                  'local_principal_name_1'                         = ''
                  'local_principal_type_desc_1'                    = ''
                  'local_principal_is_disabled_1'                  = ''
                  'local_principal_is_fixed_role_1'                = ''
                  'name_2'                                         = $row['name']
                  'product_2'                                      = $row['product']
                  'provider_2'                                     = $row['provider']
                  'data_source_2'                                  = $row['data_source']
                  'location_2'                                     = $row['location']
                  'provider_string_2'                              = $row['provider_string']
                  'catalog_2'                                      = $row['catalog']
                  'connect_timeout_2'                              = $row['connect_timeout']
                  'query_timeout_2'                                = $row['query_timeout']
                  'is_linked_2'                                    = $row['is_linked']
                  'is_remote_login_enabled_2'                      = $row['is_remote_login_enabled']
                  'is_rpc_out_enabled_2'                           = $row['is_rpc_out_enabled']
                  'is_data_access_enabled_2'                       = $row['is_data_access_enabled']
                  'is_collation_compatible_2'                      = $row['is_collation_compatible']
                  'uses_remote_collation_2'                        = $row['uses_remote_collation']
                  'collation_name_2'                               = $row['collation_name']
                  'lazy_schema_validation_2'                       = $row['lazy_schema_validation']
                  'is_system_2'                                    = $row['is_system']
                  'is_publisher_2'                                 = $row['is_publisher']
                  'is_subscriber_2'                                = $row['is_subscriber']
                  'is_distributor_2'                               = $row['is_distributor']
                  'is_nonsql_subscriber_2'                         = $row['is_nonsql_subscriber']
                  'is_remote_proc_transaction_promotion_enabled_2' = $row['is_remote_proc_transaction_promotion_enabled']
                  'is_rda_server_2'                                = $row['is_rda_server']
                  'uses_self_credential_2'                         = $row['uses_self_credential']
                  'remote_name_2'                                  = $row['remote_name']
                  'local_principal_name_2'                         = $row['local_principal_name']
                  'local_principal_type_desc_2'                    = $row['local_principal_type_desc']
                  'local_principal_is_disabled_2'                  = $row['local_principal_is_disabled']
                  'local_principal_is_fixed_role_2'                = $row['local_principal_is_fixed_role']
                  'ServerName_2'                                   = $row['ServerName']
                  'Server_2'                                       = $servers[1]
                  'Comparison'                                     = ''
               })
            }
            $objList.Add($obj)
         } # -WhenNotMatched

      $dataAdapters | % {
         $_.Dispose()
      }

      return $objList

   } # End

} # Compare-SQLServerLinkedServers


# TO DO:

<# SQL Server Credentials
#>


# TO DO:

<# SQL Server Proxies
#>


<# SQL Server Agent Jobs
#>

function New-DataAdapterForSQLServerAgentJobs {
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

         [Management.Automation.CallStackFrame] $sqlStatementLocation = (gcs)[0]; [Data.Common.DbDataAdapter] $da = New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount -Query @'
select cast(ServerProperty('ServerName') as nvarchar(128)) [ServerName],
   sj.[originating_server_id],
   lower(sj.[name]) [lower_name],
   sj.[name],
   sj.[enabled],
   sj.[description],
   sj.[start_step_id],
   sj.[category_id],
   sj.[notify_level_eventlog],
   sj.[notify_level_email],
   sj.[notify_level_netsend],
   sj.[notify_level_page],
   sj.[notify_email_operator_id],
   sj.[notify_netsend_operator_id],
   sj.[notify_page_operator_id],
   sj.[delete_level],
   coalesce(sjs1g.[number_of_job_steps], 0) [number_of_job_steps],
   sjs2.[job_id] [step_job_id],
   sjs2.[step_id],
   sjs2.[step_name] [start_step_name],
   sjs2.[subsystem],
   sjs2.[command],
   sjs2.[cmdexec_success_code],
   sjs2.[on_success_action],
   sjs2.[on_success_step_id],
   sjs2.[on_fail_action],
   sjs2.[on_fail_step_id],
   sjs2.[database_name],
   sjs2.[database_user_name],
   sjs2.[retry_attempts],
   sjs2.[retry_interval],
   sjs2.[output_file_name],
   sjs2.[last_run_outcome],
   sjs2.[last_run_duration],
   sjs2.[last_run_retries],
   sjs2.[last_run_date],
   sjs2.[last_run_time],
   sjs2.[proxy_id],
   sjs2.[step_uid],
   sp.[name] [owner_name]
from [msdb].[dbo].[sysjobs] sj
left outer join (
   select sjs1.[job_id],
      count(*) [number_of_job_steps]
   from [msdb].[dbo].[sysjobsteps] sjs1
   group by sjs1.[job_id]
) sjs1g
on sjs1g.[job_id] = sj.[job_id]
left outer join [msdb].[dbo].[sysjobsteps] sjs2
on sjs2.[job_id] = sj.[job_id]
   and sjs2.[step_id] = sj.[start_step_id]
left outer join [master].[sys].[server_principals] sp
on sp.[sid] = sj.[owner_sid]
order by lower(sj.[name]) collate Latin1_General_BIN asc;
'@

         $dataAdapterList.Add($da)

      } # % $Connection

   } # Process

   End {

      if ($nConnections -eq 2 -and $allConnectionsAreSameType) {
         [string[]] $matchColumns = , 'lower_name'
# TO DO: [command] without newlines
         [string[]] $compareColumns = 'originating_server_id', 'name', 'enabled', 'description', 'start_step_id', 'category_id', 'notify_level_eventlog', 'notify_level_email', 'notify_level_netsend', 'notify_level_page', 'notify_email_operator_id', 'notify_netsend_operator_id', 'notify_page_operator_id', 'delete_level', 'number_of_job_steps', 'step_id', 'start_step_name', 'subsystem', 'cmdexec_success_code', 'on_success_action', 'on_success_step_id', 'on_fail_action', 'on_fail_step_id', 'database_name', 'database_user_name', 'retry_attempts', 'retry_interval', 'output_file_name', 'proxy_id', 'owner_name'
#         [string[]] $compareColumns = 'originating_server_id', 'name', 'enabled', 'description', 'start_step_id', 'category_id', 'notify_level_eventlog', 'notify_level_email', 'notify_level_netsend', 'notify_level_page', 'notify_email_operator_id', 'notify_netsend_operator_id', 'notify_page_operator_id', 'delete_level', 'number_of_job_steps', 'step_id', 'start_step_name', 'subsystem', 'command', 'cmdexec_success_code', 'on_success_action', 'on_success_step_id', 'on_fail_action', 'on_fail_step_id', 'database_name', 'database_user_name', 'retry_attempts', 'retry_interval', 'output_file_name', 'proxy_id', 'owner_name'
         return $dataAdapterList, $sqlStatementLocation, $matchColumns, $compareColumns
      }
      else {
         return $dataAdapterList, $sqlStatementLocation
      }

   } # End

} # function New-DataAdapterForSQLServerAgentJobs


function Compare-SQLServerAgentJobs {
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

      [Data.Common.DbDataAdapter[]] $dataAdapters, [Management.Automation.CallStackFrame] $sqlStatementLocation, [string[]] $matchColumns, [string[]] $compareColumns = New-DataAdapterForSQLServerAgentJobs -Connection $dbConnList -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount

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
               'MatchStatus'                  = $match
               'Server_1'                     = $servers[0]
               'ServerName_1'                 = $row1['ServerName']
               'name_1'                       = $row1['name']
               'originating_server_id_1'      = $row1['originating_server_id']
               'enabled_1'                    = $row1['enabled']
               'description_1'                = $row1['description']
               'start_step_id_1'              = $row1['start_step_id']
               'category_id_1'                = $row1['category_id']
               'notify_level_eventlog_1'      = $row1['notify_level_eventlog']
               'notify_level_email_1'         = $row1['notify_level_email']
               'notify_level_netsend_1'       = $row1['notify_level_netsend']
               'notify_level_page_1'          = $row1['notify_level_page']
               'notify_email_operator_id_1'   = $row1['notify_email_operator_id']
               'notify_netsend_operator_id_1' = $row1['notify_netsend_operator_id']
               'notify_page_operator_id_1'    = $row1['notify_page_operator_id']
               'delete_level_1'               = $row1['delete_level']
               'number_of_job_steps_1'        = $row1['number_of_job_steps']
               'step_job_id_1'                = $row1['step_job_id']
               'step_id_1'                    = $row1['step_id']
               'start_step_name_1'            = $row1['start_step_name']
               'subsystem_1'                  = $row1['subsystem']
#               'command_1'                    = $row1['command']
               'cmdexec_success_code_1'       = $row1['cmdexec_success_code']
               'on_success_action_1'          = $row1['on_success_action']
               'on_success_step_id_1'         = $row1['on_success_step_id']
               'on_fail_action_1'             = $row1['on_fail_action']
               'on_fail_step_id_1'            = $row1['on_fail_step_id']
               'database_name_1'              = $row1['database_name']
               'database_user_name_1'         = $row1['database_user_name']
               'retry_attempts_1'             = $row1['retry_attempts']
               'retry_interval_1'             = $row1['retry_interval']
               'output_file_name_1'           = $row1['output_file_name']
               'last_run_outcome_1'           = $row1['last_run_outcome']
               'last_run_duration_1'          = $row1['last_run_duration']
               'last_run_retries_1'           = $row1['last_run_retries']
               'last_run_date_1'              = $row1['last_run_date']
               'last_run_time_1'              = $row1['last_run_time']
               'proxy_id_1'                   = $row1['proxy_id']
               'step_uid_1'                   = $row1['step_uid']
               'owner_name_1'                 = $row1['owner_name']
               'name_2'                       = $row2['name']
               'originating_server_id_2'      = $row2['originating_server_id']
               'enabled_2'                    = $row2['enabled']
               'description_2'                = $row2['description']
               'start_step_id_2'              = $row2['start_step_id']
               'category_id_2'                = $row2['category_id']
               'notify_level_eventlog_2'      = $row2['notify_level_eventlog']
               'notify_level_email_2'         = $row2['notify_level_email']
               'notify_level_netsend_2'       = $row2['notify_level_netsend']
               'notify_level_page_2'          = $row2['notify_level_page']
               'notify_email_operator_id_2'   = $row2['notify_email_operator_id']
               'notify_netsend_operator_id_2' = $row2['notify_netsend_operator_id']
               'notify_page_operator_id_2'    = $row2['notify_page_operator_id']
               'delete_level_2'               = $row2['delete_level']
               'number_of_job_steps_2'        = $row1['number_of_job_steps']
               'step_job_id_2'                = $row2['step_job_id']
               'step_id_2'                    = $row2['step_id']
               'start_step_name_2'            = $row2['start_step_name']
               'subsystem_2'                  = $row2['subsystem']
#               'command_2'                    = $row2['command']
               'cmdexec_success_code_2'       = $row2['cmdexec_success_code']
               'on_success_action_2'          = $row2['on_success_action']
               'on_success_step_id_2'         = $row2['on_success_step_id']
               'on_fail_action_2'             = $row2['on_fail_action']
               'on_fail_step_id_2'            = $row2['on_fail_step_id']
               'database_name_2'              = $row2['database_name']
               'database_user_name_2'         = $row2['database_user_name']
               'retry_attempts_2'             = $row2['retry_attempts']
               'retry_interval_2'             = $row2['retry_interval']
               'output_file_name_2'           = $row2['output_file_name']
               'last_run_outcome_2'           = $row2['last_run_outcome']
               'last_run_duration_2'          = $row2['last_run_duration']
               'last_run_retries_2'           = $row2['last_run_retries']
               'last_run_date_2'              = $row2['last_run_date']
               'last_run_time_2'              = $row2['last_run_time']
               'proxy_id_2'                   = $row2['proxy_id']
               'step_uid_2'                   = $row2['step_uid']
               'owner_name_2'                 = $row2['owner_name']
               'ServerName_2'                 = $row2['ServerName']
               'Server_2'                     = $servers[1]
               'Comparison'                   = $comparison
            })
            $objList.Add($obj)
         } `
         -WhenNotMatched {
            param([int] $which, [Data.DataRow] $row)
            if ($which -eq 1) {
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                  = 'Extra / Missing'
                  'Server_1'                     = $servers[0]
                  'ServerName_1'                 = $row['ServerName']
                  'name_1'                       = $row['name']
                  'originating_server_id_1'      = $row['originating_server_id']
                  'enabled_1'                    = $row['enabled']
                  'description_1'                = $row['description']
                  'start_step_id_1'              = $row['start_step_id']
                  'category_id_1'                = $row['category_id']
                  'notify_level_eventlog_1'      = $row['notify_level_eventlog']
                  'notify_level_email_1'         = $row['notify_level_email']
                  'notify_level_netsend_1'       = $row['notify_level_netsend']
                  'notify_level_page_1'          = $row['notify_level_page']
                  'notify_email_operator_id_1'   = $row['notify_email_operator_id']
                  'notify_netsend_operator_id_1' = $row['notify_netsend_operator_id']
                  'notify_page_operator_id_1'    = $row['notify_page_operator_id']
                  'delete_level_1'               = $row['delete_level']
                  'number_of_job_steps_1'        = $row['number_of_job_steps']
                  'step_job_id_1'                = $row['step_job_id']
                  'step_id_1'                    = $row['step_id']
                  'start_step_name_1'            = $row['start_step_name']
                  'subsystem_1'                  = $row['subsystem']
#                  'command_1'                    = $row['command']
                  'cmdexec_success_code_1'       = $row['cmdexec_success_code']
                  'on_success_action_1'          = $row['on_success_action']
                  'on_success_step_id_1'         = $row['on_success_step_id']
                  'on_fail_action_1'             = $row['on_fail_action']
                  'on_fail_step_id_1'            = $row['on_fail_step_id']
                  'database_name_1'              = $row['database_name']
                  'database_user_name_1'         = $row['database_user_name']
                  'retry_attempts_1'             = $row['retry_attempts']
                  'retry_interval_1'             = $row['retry_interval']
                  'output_file_name_1'           = $row['output_file_name']
                  'last_run_outcome_1'           = $row['last_run_outcome']
                  'last_run_duration_1'          = $row['last_run_duration']
                  'last_run_retries_1'           = $row['last_run_retries']
                  'last_run_date_1'              = $row['last_run_date']
                  'last_run_time_1'              = $row['last_run_time']
                  'proxy_id_1'                   = $row['proxy_id']
                  'step_uid_1'                   = $row['step_uid']
                  'owner_name_1'                 = $row['owner_name']
                  'name_2'                       = ''
                  'originating_server_id_2'      = ''
                  'enabled_2'                    = ''
                  'description_2'                = ''
                  'start_step_id_2'              = ''
                  'category_id_2'                = ''
                  'notify_level_eventlog_2'      = ''
                  'notify_level_email_2'         = ''
                  'notify_level_netsend_2'       = ''
                  'notify_level_page_2'          = ''
                  'notify_email_operator_id_2'   = ''
                  'notify_netsend_operator_id_2' = ''
                  'notify_page_operator_id_2'    = ''
                  'delete_level_2'               = ''
                  'number_of_job_steps_2'        = ''
                  'step_job_id_2'                = ''
                  'step_id_2'                    = ''
                  'start_step_name_2'            = ''
                  'subsystem_2'                  = ''
#                  'command_2'                    = ''
                  'cmdexec_success_code_2'       = ''
                  'on_success_action_2'          = ''
                  'on_success_step_id_2'         = ''
                  'on_fail_action_2'             = ''
                  'on_fail_step_id_2'            = ''
                  'database_name_2'              = ''
                  'database_user_name_2'         = ''
                  'retry_attempts_2'             = ''
                  'retry_interval_2'             = ''
                  'output_file_name_2'           = ''
                  'last_run_outcome_2'           = ''
                  'last_run_duration_2'          = ''
                  'last_run_retries_2'           = ''
                  'last_run_date_2'              = ''
                  'last_run_time_2'              = ''
                  'proxy_id_2'                   = ''
                  'step_uid_2'                   = ''
                  'owner_name_2'                 = ''
                  'ServerName_2'                 = ''
                  'Server_2'                     = $servers[1]
                  'Comparison'                   = ''
               })
            }
            else { # $which -eq 2
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'                  = 'Missing / Extra'
                  'Server_1'                     = $servers[0]
                  'ServerName_1'                 = ''
                  'name_1'                       = ''
                  'originating_server_id_1'      = ''
                  'enabled_1'                    = ''
                  'description_1'                = ''
                  'start_step_id_1'              = ''
                  'category_id_1'                = ''
                  'notify_level_eventlog_1'      = ''
                  'notify_level_email_1'         = ''
                  'notify_level_netsend_1'       = ''
                  'notify_level_page_1'          = ''
                  'notify_email_operator_id_1'   = ''
                  'notify_netsend_operator_id_1' = ''
                  'notify_page_operator_id_1'    = ''
                  'delete_level_1'               = ''
                  'number_of_job_steps_1'        = ''
                  'step_job_id_1'                = ''
                  'step_id_1'                    = ''
                  'start_step_name_1'            = ''
                  'subsystem_1'                  = ''
#                  'command_1'                    = ''
                  'cmdexec_success_code_1'       = ''
                  'on_success_action_1'          = ''
                  'on_success_step_id_1'         = ''
                  'on_fail_action_1'             = ''
                  'on_fail_step_id_1'            = ''
                  'database_name_1'              = ''
                  'database_user_name_1'         = ''
                  'retry_attempts_1'             = ''
                  'retry_interval_1'             = ''
                  'output_file_name_1'           = ''
                  'last_run_outcome_1'           = ''
                  'last_run_duration_1'          = ''
                  'last_run_retries_1'           = ''
                  'last_run_date_1'              = ''
                  'last_run_time_1'              = ''
                  'proxy_id_1'                   = ''
                  'step_uid_1'                   = ''
                  'owner_name_1'                 = ''
                  'name_2'                       = $row['name']
                  'originating_server_id_2'      = $row['originating_server_id']
                  'enabled_2'                    = $row['enabled']
                  'description_2'                = $row['description']
                  'start_step_id_2'              = $row['start_step_id']
                  'category_id_2'                = $row['category_id']
                  'notify_level_eventlog_2'      = $row['notify_level_eventlog']
                  'notify_level_email_2'         = $row['notify_level_email']
                  'notify_level_netsend_2'       = $row['notify_level_netsend']
                  'notify_level_page_2'          = $row['notify_level_page']
                  'notify_email_operator_id_2'   = $row['notify_email_operator_id']
                  'notify_netsend_operator_id_2' = $row['notify_netsend_operator_id']
                  'notify_page_operator_id_2'    = $row['notify_page_operator_id']
                  'delete_level_2'               = $row['delete_level']
                  'number_of_job_steps_2'        = $row['number_of_job_steps']
                  'step_job_id_2'                = $row['step_job_id']
                  'step_id_2'                    = $row['step_id']
                  'start_step_name_2'            = $row['start_step_name']
                  'subsystem_2'                  = $row['subsystem']
#                  'command_2'                    = $row['command']
                  'cmdexec_success_code_2'       = $row['cmdexec_success_code']
                  'on_success_action_2'          = $row['on_success_action']
                  'on_success_step_id_2'         = $row['on_success_step_id']
                  'on_fail_action_2'             = $row['on_fail_action']
                  'on_fail_step_id_2'            = $row['on_fail_step_id']
                  'database_name_2'              = $row['database_name']
                  'database_user_name_2'         = $row['database_user_name']
                  'retry_attempts_2'             = $row['retry_attempts']
                  'retry_interval_2'             = $row['retry_interval']
                  'output_file_name_2'           = $row['output_file_name']
                  'last_run_outcome_2'           = $row['last_run_outcome']
                  'last_run_duration_2'          = $row['last_run_duration']
                  'last_run_retries_2'           = $row['last_run_retries']
                  'last_run_date_2'              = $row['last_run_date']
                  'last_run_time_2'              = $row['last_run_time']
                  'proxy_id_2'                   = $row['proxy_id']
                  'step_uid_2'                   = $row['step_uid']
                  'owner_name_2'                 = $row['owner_name']
                  'ServerName_2'                 = $row['ServerName']
                  'Server_2'                     = $servers[1]
                  'Comparison'                   = ''
               })
            }
            $objList.Add($obj)
         } # -WhenNotMatched
         
      $dataAdapters | % {
         $_.Dispose()
      }

      return $objList

   } # End

} # function Compare-SQLServerAgentJobs


<# SQL Server Agent Job Steps and Proxies
#>

function New-DataAdapterForSQLServerAgentJobStepsAndProxies {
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

         [Management.Automation.CallStackFrame] $sqlStatementLocation = (gcs)[0]; [Data.Common.DbDataAdapter] $da = New-DataAdapter -Connection $conn -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount -Query @'
select cast(ServerProperty('ServerName') as nvarchar(128)) [ServerName],
   lower(j.[name]) [lower_job_name],
   j.[name] [job_name],
   js.[job_id],
   lower(concat(js.[step_id], N' ', js.[step_name])) [lower_job_step_id_name],
   js.[step_id],
   js.[step_name],
   js.[subsystem],
   js.[command],
   js.[cmdexec_success_code],
   js.[on_success_action],
   js.[on_success_step_id],
   js.[on_fail_action],
   js.[on_fail_step_id],
   js.[database_name],
   js.[database_user_name],
   js.[retry_attempts],
   js.[retry_interval],
   js.[output_file_name],
   js.[last_run_outcome],
   js.[last_run_duration],
   js.[last_run_retries],
   js.[last_run_date],
   js.[last_run_time],
   js.[proxy_id] [job_step_proxy_id],
   js.[step_uid],
   px.[proxy_id],
   px.[name] [proxy_name],
   px.[credential_id],
   px.[enabled],
   px.[description],
   CONVERT(nvarchar(200), px.[user_sid], 1) [user_sid],
   px.[credential_date_created]
from [msdb].[dbo].[sysjobs] j
left outer join [msdb].[dbo].[sysjobsteps] js
on js.[job_id] = j.[job_id]
left outer join [msdb].[dbo].[sysproxies] px
on px.[proxy_id] = js.[proxy_id]
order by lower(j.[name]) collate Latin1_General_BIN asc,
   lower(concat(js.[step_id], N' ', js.[step_name])) collate Latin1_General_BIN asc;
'@

         $dataAdapterList.Add($da)

      } # % $Connection

   } # Process

   End {

      if ($nConnections -eq 2 -and $allConnectionsAreSameType) {
         [string[]] $matchColumns = 'lower_job_name', 'lower_job_step_id_name'
# TO DO: [command] without newlines
         [string[]] $compareColumns = 'step_id', 'step_name', 'subsystem', 'cmdexec_success_code', 'on_success_action', 'on_success_step_id', 'on_fail_action', 'on_fail_step_id', 'database_name', 'database_user_name', 'retry_attempts', 'retry_interval', 'output_file_name', 'proxy_name', 'enabled', 'description'
#         [string[]] $compareColumns = 'step_id', 'step_name', 'subsystem', 'command', 'cmdexec_success_code', 'on_success_action', 'on_success_step_id', 'on_fail_action', 'on_fail_step_id', 'database_name', 'database_user_name', 'retry_attempts', 'retry_interval', 'output_file_name', 'proxy_name', 'enabled', 'description'
         return $dataAdapterList, $sqlStatementLocation, $matchColumns, $compareColumns
      }
      else {
         return $dataAdapterList, $sqlStatementLocation
      }

   } # End

} # function New-DataAdapterForSQLServerAgentJobStepsAndProxies


function Compare-SQLServerAgentJobStepsAndProxies {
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

      [Data.Common.DbDataAdapter[]] $dataAdapters, [Management.Automation.CallStackFrame] $sqlStatementLocation, [string[]] $matchColumns, [string[]] $compareColumns = New-DataAdapterForSQLServerAgentJobStepsAndProxies -Connection $dbConnList -CommandTimeout $CommandTimeout -CallStackCount $CallStackCount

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
               'MatchStatus'               = $match
               'Server_1'                  = $servers[0]
               'ServerName_1'              = $row1['ServerName']
               'job_name_1'                = $row1['job_name']
               'job_id_1'                  = $row1['job_id']
               'step_id_1'                 = $row1['step_id']
               'step_name_1'               = $row1['step_name']
               'subsystem_1'               = $row1['subsystem']
#               'command_1'                 = $row1['command']
               'cmdexec_success_code_1'    = $row1['cmdexec_success_code']
               'on_success_action_1'       = $row1['on_success_action']
               'on_success_step_id_1'      = $row1['on_success_step_id']
               'on_fail_action_1'          = $row1['on_fail_action']
               'on_fail_step_id_1'         = $row1['on_fail_step_id']
               'database_name_1'           = $row1['database_name']
               'database_user_name_1'      = $row1['database_user_name']
               'retry_attempts_1'          = $row1['retry_attempts']
               'retry_interval_1'          = $row1['retry_interval']
               'output_file_name_1'        = $row1['output_file_name']
               'last_run_outcome_1'        = $row1['last_run_outcome']
               'last_run_duration_1'       = $row1['last_run_duration']
               'last_run_retries_1'        = $row1['last_run_retries']
               'last_run_date_1'           = $row1['last_run_date']
               'last_run_time_1'           = $row1['last_run_time']
               'job_step_proxy_id_1'       = $row1['job_step_proxy_id']
               'step_uid_1'                = $row1['step_uid']
               'proxy_id_1'                = $row1['proxy_id']
               'proxy_name_1'              = $row1['proxy_name']
               'credential_id_1'           = $row1['credential_id']
               'enabled_1'                 = $row1['enabled']
               'description_1'             = $row1['description']
               'user_sid_1'                = $row1['user_sid']
               'credential_date_created_1' = $row1['credential_date_created']
               'job_name_2'                = $row2['job_name']
               'job_id_2'                  = $row2['job_id']
               'step_id_2'                 = $row2['step_id']
               'step_name_2'               = $row2['step_name']
               'subsystem_2'               = $row2['subsystem']
#               'command_2'                 = $row2['command']
               'cmdexec_success_code_2'    = $row2['cmdexec_success_code']
               'on_success_action_2'       = $row2['on_success_action']
               'on_success_step_id_2'      = $row2['on_success_step_id']
               'on_fail_action_2'          = $row2['on_fail_action']
               'on_fail_step_id_2'         = $row2['on_fail_step_id']
               'database_name_2'           = $row2['database_name']
               'database_user_name_2'      = $row2['database_user_name']
               'retry_attempts_2'          = $row2['retry_attempts']
               'retry_interval_2'          = $row2['retry_interval']
               'output_file_name_2'        = $row2['output_file_name']
               'last_run_outcome_2'        = $row2['last_run_outcome']
               'last_run_duration_2'       = $row2['last_run_duration']
               'last_run_retries_2'        = $row2['last_run_retries']
               'last_run_date_2'           = $row2['last_run_date']
               'last_run_time_2'           = $row2['last_run_time']
               'job_step_proxy_id_2'       = $row2['job_step_proxy_id']
               'step_uid_2'                = $row2['step_uid']
               'proxy_id_2'                = $row2['proxy_id']
               'proxy_name_2'              = $row2['proxy_name']
               'credential_id_2'           = $row2['credential_id']
               'enabled_2'                 = $row2['enabled']
               'description_2'             = $row2['description']
               'user_sid_2'                = $row2['user_sid']
               'credential_date_created_2' = $row2['credential_date_created']
               'ServerName_2'              = $row2['ServerName']
               'Server_2'                  = $servers[1]
               'Comparison'                = $comparison
            })
            $objList.Add($obj)
         } `
         -WhenNotMatched {
            param([int] $which, [Data.DataRow] $row)
            if ($which -eq 1) {
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'               = 'Extra / Missing'
                  'Server_1'                  = $servers[0]
                  'ServerName_1'              = $row['ServerName']
                  'job_name_1'                = $row['job_name']
                  'job_id_1'                  = $row['job_id']
                  'step_id_1'                 = $row['step_id']
                  'step_name_1'               = $row['step_name']
                  'subsystem_1'               = $row['subsystem']
#                  'command_1'                 = $row['command']
                  'cmdexec_success_code_1'    = $row['cmdexec_success_code']
                  'on_success_action_1'       = $row['on_success_action']
                  'on_success_step_id_1'      = $row['on_success_step_id']
                  'on_fail_action_1'          = $row['on_fail_action']
                  'on_fail_step_id_1'         = $row['on_fail_step_id']
                  'database_name_1'           = $row['database_name']
                  'database_user_name_1'      = $row['database_user_name']
                  'retry_attempts_1'          = $row['retry_attempts']
                  'retry_interval_1'          = $row['retry_interval']
                  'output_file_name_1'        = $row['output_file_name']
                  'last_run_outcome_1'        = $row['last_run_outcome']
                  'last_run_duration_1'       = $row['last_run_duration']
                  'last_run_retries_1'        = $row['last_run_retries']
                  'last_run_date_1'           = $row['last_run_date']
                  'last_run_time_1'           = $row['last_run_time']
                  'job_step_proxy_id_1'       = $row['job_step_proxy_id']
                  'step_uid_1'                = $row['step_uid']
                  'proxy_id_1'                = $row['proxy_id']
                  'proxy_name_1'              = $row['proxy_name']
                  'credential_id_1'           = $row['credential_id']
                  'enabled_1'                 = $row['enabled']
                  'description_1'             = $row['description']
                  'user_sid_1'                = $row['user_sid']
                  'credential_date_created_1' = $row['credential_date_created']
                  'job_name_2'                = ''
                  'job_id_2'                  = ''
                  'step_id_2'                 = ''
                  'step_name_2'               = ''
                  'subsystem_2'               = ''
#                  'command_2'                 = ''
                  'cmdexec_success_code_2'    = ''
                  'on_success_action_2'       = ''
                  'on_success_step_id_2'      = ''
                  'on_fail_action_2'          = ''
                  'on_fail_step_id_2'         = ''
                  'database_name_2'           = ''
                  'database_user_name_2'      = ''
                  'retry_attempts_2'          = ''
                  'retry_interval_2'          = ''
                  'output_file_name_2'        = ''
                  'last_run_outcome_2'        = ''
                  'last_run_duration_2'       = ''
                  'last_run_retries_2'        = ''
                  'last_run_date_2'           = ''
                  'last_run_time_2'           = ''
                  'job_step_proxy_id_2'       = ''
                  'step_uid_2'                = ''
                  'proxy_id_2'                = ''
                  'proxy_name_2'              = ''
                  'credential_id_2'           = ''
                  'enabled_2'                 = ''
                  'description_2'             = ''
                  'user_sid_2'                = ''
                  'credential_date_created_2' = ''
                  'ServerName_2'              = ''
                  'Server_2'                  = $servers[1]
                  'Comparison'                = ''
               })
            }
            else { # $which -eq 2
               [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
                  'MatchStatus'               = 'Missing / Extra'
                  'Server_1'                  = $servers[0]
                  'ServerName_1'              = ''
                  'job_name_1'                = ''
                  'job_id_1'                  = ''
                  'step_id_1'                 = ''
                  'step_name_1'               = ''
                  'subsystem_1'               = ''
#                  'command_1'                 = ''
                  'cmdexec_success_code_1'    = ''
                  'on_success_action_1'       = ''
                  'on_success_step_id_1'      = ''
                  'on_fail_action_1'          = ''
                  'on_fail_step_id_1'         = ''
                  'database_name_1'           = ''
                  'database_user_name_1'      = ''
                  'retry_attempts_1'          = ''
                  'retry_interval_1'          = ''
                  'output_file_name_1'        = ''
                  'last_run_outcome_1'        = ''
                  'last_run_duration_1'       = ''
                  'last_run_retries_1'        = ''
                  'last_run_date_1'           = ''
                  'last_run_time_1'           = ''
                  'job_step_proxy_id_1'       = ''
                  'step_uid_1'                = ''
                  'proxy_id_1'                = ''
                  'proxy_name_1'              = ''
                  'credential_id_1'           = ''
                  'enabled_1'                 = ''
                  'description_1'             = ''
                  'user_sid_1'                = ''
                  'credential_date_created_1' = ''
                  'job_name_2'                = $row['job_name']
                  'job_id_2'                  = $row['job_id']
                  'step_id_2'                 = $row['step_id']
                  'step_name_2'               = $row['step_name']
                  'subsystem_2'               = $row['subsystem']
#                  'command_2'                 = $row['command']
                  'cmdexec_success_code_2'    = $row['cmdexec_success_code']
                  'on_success_action_2'       = $row['on_success_action']
                  'on_success_step_id_2'      = $row['on_success_step_id']
                  'on_fail_action_2'          = $row['on_fail_action']
                  'on_fail_step_id_2'         = $row['on_fail_step_id']
                  'database_name_2'           = $row['database_name']
                  'database_user_name_2'      = $row['database_user_name']
                  'retry_attempts_2'          = $row['retry_attempts']
                  'retry_interval_2'          = $row['retry_interval']
                  'output_file_name_2'        = $row['output_file_name']
                  'last_run_outcome_2'        = $row['last_run_outcome']
                  'last_run_duration_2'       = $row['last_run_duration']
                  'last_run_retries_2'        = $row['last_run_retries']
                  'last_run_date_2'           = $row['last_run_date']
                  'last_run_time_2'           = $row['last_run_time']
                  'job_step_proxy_id_2'       = $row['job_step_proxy_id']
                  'step_uid_2'                = $row['step_uid']
                  'proxy_id_2'                = $row['proxy_id']
                  'proxy_name_2'              = $row['proxy_name']
                  'credential_id_2'           = $row['credential_id']
                  'enabled_2'                 = $row['enabled']
                  'description_2'             = $row['description']
                  'user_sid_2'                = $row['user_sid']
                  'credential_date_created_2' = $row['credential_date_created']
                  'ServerName_2'              = $row['ServerName']
                  'Server_2'                  = $servers[1]
                  'Comparison'                = ''
               })
            }
            $objList.Add($obj)
         } # -WhenNotMatched
         
      $dataAdapters | % {
         $_.Dispose()
      }

      return $objList

   } # End

} # function Compare-SQLServerAgentJobStepsAndProxies
