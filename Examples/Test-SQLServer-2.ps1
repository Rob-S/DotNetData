<# DotNetData/Examples/Test-SQLServer-2.ps1
#>


Clear-Host

# SQL Server

[Data.SqlClient.SqlConnection] $conn = New-SqlServerConnection -Server 'CharDevApps01.RPC.RandallPub.net' -IntegratedSecurity -DatabaseName 'model'

[string] $query1 = 'select db.[name] [database_name], db.[recovery_model] from [master].[sys].[databases] db order by db.[name] asc;'
[string] $query2 = 'select sj.[name] from [msdb].[dbo].[sysjobs] sj order by sj.[name] asc; select sjs.[step_name] from [msdb].[dbo].[sysjobsteps] sjs order by sjs.[step_name] asc;'
[string] $query3 = 'select sj.[name] from [sysjobs] sj order by sj.[name] asc;'
   # Need to specify -Database 'msdb' for query3

# DataAdapters

[Data.SqlClient.SqlDataAdapter] $da1 = New-DataAdapter -Connection $conn -Query $query1
[Data.SqlClient.SqlDataAdapter] $da2 = New-DataAdapter -Connection $conn -Query $query2
[Data.SqlClient.SqlDataAdapter] $da3 = New-DataAdapter -Connection $conn -Query $query3

# Multiple queries with a single DataSet

Write-Output -InputObject ''
[Data.DataSet] $ds = New-DataSet
#[Data.DataRow[]] $rows = Get-Rows -Database 'msdb' -DataAdapter $da1, $da2, $da3 -DataSet $ds
[Data.DataRow[]] $rows = $da1, $da2, $da3 | Get-Rows -Database 'msdb' -DataSet $ds
Write-Warning -Message "ds # Tables: $($ds.Tables.Count)"
Write-Warning -Message "DataSet '$($ds.DataSetName)' Tables[0] '$($ds.Tables[0].TableName)' # Rows: $(($ds.Tables[0] | Measure-Object).Count) $($rows.Count)"
[Data.DataRow[]] $rows = Get-Rows -DataSet $ds -DataSetIndex 0 -TableIndex 0
Write-Warning -Message "DataSet '$($ds.DataSetName)' Tables[0] '$($ds.Tables[0].TableName)' # Rows: $(($ds.Tables[0] | Measure-Object).Count) $($rows.Count)"
[Data.DataRow[]] $rows = Get-Rows -DataSet $ds -DataSetIndex 0 -TableIndex 1
Write-Warning -Message "DataSet '$($ds.DataSetName)' Tables[1] '$($ds.Tables[1].TableName)' # Rows: $(($ds.Tables[1] | Measure-Object).Count) $($rows.Count)"
[Data.DataRow[]] $rows = Get-Rows -DataSet $ds -DataSetIndex 0 -TableIndex 2
Write-Warning -Message "DataSet '$($ds.DataSetName)' Tables[2] '$($ds.Tables[2].TableName)' # Rows: $(($ds.Tables[2] | Measure-Object).Count) $($rows.Count)"
[Data.DataRow[]] $rows = Get-Rows -DataSet $ds -DataSetIndex 0 -TableIndex 3
Write-Warning -Message "DataSet '$($ds.DataSetName)' Tables[3] '$($ds.Tables[3].TableName)' # Rows: $(($ds.Tables[3] | Measure-Object).Count) $($rows.Count)"
[Data.DataRow[]] $rows = Get-Rows -DataSet $ds -DataSetIndex 0 -TableIndex 4
[Data.DataRow[]] $rows = Get-Rows -DataSet $ds -DataSetIndex 1 -TableIndex 0

# Multiple queries with multiple DataSets

Write-Output -InputObject ''
[Data.DataSet] $ds1 = New-DataSet
[Data.DataSet] $ds2 = New-DataSet
[Data.DataSet] $ds3 = New-DataSet
[Data.DataRow[]] $rows = Get-Rows -Database 'msdb' -DataAdapter $da1, $da2, $da3 -DataSet $ds1, $ds2, $ds3
#[Data.DataRow[]] $rows = $da1, $da2, $da3 | Get-Rows -Database 'msdb' -DataSet $ds1, $ds2, $ds3
Write-Warning -Message "DataSet ds1 '$($ds1.DataSetName)' # Tables: $($ds1.Tables.Count)"
[Data.DataRow[]] $rows = Get-Rows -DataSet $ds1, $ds2, $ds3 -DataSetIndex 0 -TableIndex 0
Write-Warning -Message "DataSet ds1 Tables[0] '$($ds1.Tables[0].TableName)' # Rows: $(($ds1.Tables[0] | Measure-Object).Count) $($rows.Count)"
Write-Warning -Message "DataSet ds1 '$($ds2.DataSetName)' # Tables: $($ds2.Tables.Count)"
[Data.DataRow[]] $rows = Get-Rows -DataSet $ds1, $ds2, $ds3 -DataSetIndex 1 -TableIndex 0
Write-Warning -Message "DataSet ds1 Tables[0] '$($ds1.Tables[0].TableName)' # Rows: $(($ds1.Tables[0] | Measure-Object).Count) $($rows.Count)"
Write-Warning -Message "DataSet ds2 Tables[0] '$($ds2.Tables[0].TableName)' # Rows: $(($ds2.Tables[0] | Measure-Object).Count) $($rows.Count)"
[Data.DataRow[]] $rows = Get-Rows -DataSet $ds1, $ds2, $ds3 -DataSetIndex 1 -TableIndex 1
Write-Warning -Message "DataSet ds2 Tables[1] '$($ds2.Tables[1].TableName)' # Rows: $(($ds2.Tables[1] | Measure-Object).Count) $($rows.Count)"
Write-Warning -Message "DataSet ds3 '$($ds3.DataSetName)' # Tables: $($ds3.Tables.Count)"
[Data.DataRow[]] $rows = Get-Rows -DataSet $ds1, $ds2, $ds3 -DataSetIndex 2 -TableIndex 0
Write-Warning -Message "DataSet ds3 Tables[0] '$($ds3.Tables[0].TableName)' # Rows: $(($ds3.Tables[0] | Measure-Object).Count) $($rows.Count)"
[Data.DataRow[]] $rows = Get-Rows -DataSet $ds1, $ds2, $ds3 -DataSetIndex 3 -TableIndex 0

# Get-Databases

Write-Output -InputObject ''
[Collections.Generic.List[PSObject]] $dbs = Get-Databases -Connection $conn
#$dbs | Format-Table -AutoSize

# ForEachDatabase

Write-Output -InputObject ''
[string] $query4 = 'select db_id() [database_id], db_name() [database_name], count(*) [count] from [sys].[objects] o;'
[Data.SqlClient.SqlDataAdapter] $da4 = New-DataAdapter -Connection $conn -Query $query4
[Data.DataSet] $ds4 = New-DataSet
[Data.DataRow[]] $rows = Get-Rows -ForEachDatabase -DataAdapter $da4 -DataSet $ds4
Write-Warning -Message "DataSet ds4 '$($ds4.DataSetName)' # Tables: $($ds4.Tables.Count)"
# TO DO: same but with rows - $ds4.Tables includes: RowError, RowState, Table, ItemArray and HasErrors
@($ds4.Tables) | Format-Table -Property *

# Compare

[string] $query5 = @"
   select lower(db_name()) [lower_database_name],
      db_name() [database_name],
      lower(o.[type_desc]) [lower_type_desc],
      o.[type_desc],
      count(*) [count]
   from [sys].[objects] o
   group by o.[type_desc]
   order by lower(o.[type_desc]) asc;
"@
[Data.SqlClient.SqlConnection] $conn2 = New-SqlServerConnection -Server 'CharStgApps01.RPC.RandallPub.net' -IntegratedSecurity -DatabaseName 'model'
[Data.SqlClient.SqlDataAdapter] $da5a = New-DataAdapter -Connection $conn -Query $query5
[Data.SqlClient.SqlDataAdapter] $da5b = New-DataAdapter -Connection $conn2 -Query $query5

[Collections.Generic.List[object]] $objList = New-Object -TypeName 'Collections.Generic.List[object]'

# Compare - DataBases from Pipeline

$objList.Clear()
'master', 'model', 'msdb', 'DBA', 'RDBIWork', 'ScrapeStaging' | Compare-Data -DataAdapters $da5a, $da5b -MatchColumns 'lower_database_name', 'lower_type_desc' -CompareColumns 'count' `
   -WhenMatched {
      param([Data.DataRow] $row1, [Data.DataRow] $row2, [int] $same, [int] $diff)
      if ($diff -eq 0) {
         [string] $comparison = "all same, none different"
      }
      else {
         [string] $comparison = "${same} same, ${diff} different"
      }
      [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
         'DataSource1'     = $da5a.SelectCommand.Connection.DataSource
         'database_name_1' = $row1['database_name']
         'type_desc_1'     = $row1['type_desc']
         'count_1'         = $row1['count']
         'database_name_2' = $row2['database_name']
         'type_desc_2'     = $row2['type_desc']
         'count_2'         = $row2['count']
         'DataSource2'     = $da5b.SelectCommand.Connection.DataSource
         'Comparison'      = $comparison
      })
      $objList.Add($obj)
   } `
   -WhenNotMatched {
      param([int] $which, [Data.DataRow] $row)
      if ($which -eq 1) {
         [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
            'DataSource1'     = $da5a.SelectCommand.Connection.DataSource
            'database_name_1' = $row['database_name']
            'type_desc_1'     = $row['type_desc']
            'count_1'         = $row['count']
            'database_name_2' = ''
            'type_desc_2'     = ''
            'count_2'         = ''
            'DataSource2'     = ''
            'Comparison'      = ''
         })
      }
      else { # $which -eq 2
         [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
            'DataSource1'     = ''
            'database_name_1' = ''
            'type_desc_1'     = ''
            'count_1'         = ''
            'database_name_2' = $row['database_name']
            'type_desc_2'     = $row['type_desc']
            'count_2'         = $row['count']
            'DataSource2'     = $da5b.SelectCommand.Connection.DataSource
            'Comparison'      = ''
         })
      }
      $objList.Add($obj)
   }
$objList | Format-Table -AutoSize

# Compare - DataAdapters from Pipeline

$objList.Clear()
$da5a, $da5b | Compare-Data -ForEachDatabase -MatchColumns 'lower_type_desc' -CompareColumns 'count' `
   -WhenMatched {
      param([Data.DataRow] $row1, [Data.DataRow] $row2, [int] $same, [int] $diff)
      if ($diff -eq 0) {
         [string] $comparison = "all same, none different"
      }
      else {
         [string] $comparison = "${same} same, ${diff} different"
      }
      [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
         'DataSource1'     = $da5a.SelectCommand.Connection.DataSource
         'database_name_1' = $row1['database_name']
         'type_desc_1'     = $row1['type_desc']
         'count_1'         = $row1['count']
         'database_name_2' = $row2['database_name']
         'type_desc_2'     = $row2['type_desc']
         'count_2'         = $row2['count']
         'DataSource2'     = $da5b.SelectCommand.Connection.DataSource
         'Comparison'      = $comparison
      })
      $objList.Add($obj)
   } `
   -WhenNotMatched {
      param([int] $which, [Data.DataRow] $row)
      if ($which -eq 1) {
         [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
            'DataSource1'     = $da5a.SelectCommand.Connection.DataSource
            'database_name_1' = $row['database_name']
            'type_desc_1'     = $row['type_desc']
            'count_1'         = $row['count']
            'database_name_2' = ''
            'type_desc_2'     = ''
            'count_2'         = ''
            'DataSource2'     = ''
            'Comparison'      = ''
         })
      }
      else { # $which -eq 2
         [Object] $obj = New-Object -TypeName 'PSObject' -Property ([ordered]@{
            'DataSource1'     = ''
            'database_name_1' = ''
            'type_desc_1'     = ''
            'count_1'         = ''
            'database_name_2' = $row['database_name']
            'type_desc_2'     = $row['type_desc']
            'count_2'         = $row['count']
            'DataSource2'     = $da5b.SelectCommand.Connection.DataSource
            'Comparison'      = ''
         })
      }
      $objList.Add($obj)
   }
$objList | Format-Table -AutoSize
