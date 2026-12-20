<# DotNetData/Public/PostgreSQL/PostgreSQLConnection.ps1

Requires System.Threading.Tasks.Extensions 4.2.0.0
else Open() throws error:
Exception calling "Open" with "0" argument(s): "Could not load file or assembly 'System.Threading.Tasks.Extensions, Version=4.2.0.0, Culture=neutral, 
PublicKeyToken=cc7b13ffcd2ddd51' or one of its dependencies. The system cannot find the file specified."

Use Npgsql 4.0.12
Install-Package -Name 'Npgsql' -RequiredVersion '4.0.12' -Source 'nuget.org' -Scope 'AllUsers'

#>


[Boolean] $Script:firstPostgreSQLConn = $true

$Script:pgcsb = $null

function New-PostgreSQLConnection {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.Common.DbConnection[]])]
   Param(
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [Switch] $Redshift,
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [String[]] $HostName,
      [Parameter(Position = 1, Mandatory = $false, ValueFromPipeline = $false)]
      [ValidateRange(-1,65535)]
      [int] $Port = -1,
      [Parameter(Position = 2, Mandatory = $true, ValueFromPipeline = $false)]
      [String] $UserName = [NullString]::Value,
      [Parameter(Position = 3, Mandatory = $false, ValueFromPipeline = $false)]
      [String] $DatabaseName = 'postgres',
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

      if ($Script:firstPostgreSQLConn) {
         $Script:firstPostgreSQLConn = $false

         [bool] $ok = Test-IsTypeLoaded -FullTypeName 'Npgsql.NpgsqlConnection'
         if (-not $ok) {

#            [Object] $pgsqlConfig = Get-DotNetDataConfiguration -DBMS 'PostgreSQL'

         # Load the DLLs for PostgreSQL

<#
$DllDir = "C:\YourFolderWithNet461Binaries"
# 1. Load the lowest core runtime dependencies first
Add-Type -Path (Join-Path $DllDir "System.Runtime.CompilerServices.Unsafe.dll")
Add-Type -Path (Join-Path $DllDir "System.ValueTuple.dll")
# 2. Load mid-tier extensions
Add-Type -Path (Join-Path $DllDir "System.Memory.dll")
Add-Type -Path (Join-Path $DllDir "System.Threading.Tasks.Extensions.dll")
# 3. Load Npgsql last, now that its environment dependencies are loaded
Add-Type -Path (Join-Path $DllDir "Npgsql.dll")
#>

            Write-Warning -Message 'Loading Npgsql DLLs for PostgreSQL'
            [string] $binDirPath = Join-Path -Path $env:USERPROFILE -ChildPath 'bin'
            [string] $npgsqlDirPath = Join-Path -Path $binDirPath -ChildPath 'Npgsql_4.0.12' | Join-Path -ChildPath $PSEdition
            Import-Dll -UsingAddType -DllDirPath $npgsqlDirPath -DllName 'System.Runtime.CompilerServices.Unsafe.dll', 'System.ValueTuple.dll', 'System.Memory.dll', 'System.Threading.Tasks.Extensions.dll', 'Npgsql.dll'

         } # if (-not $ok)

      } # if ($Script:firstPostgreSQLConn)

   # Initialize script variable - ConnectionStringBuilder

# IMPL: PostgreSQL Providers classes:
# Open Source: [Npgsql.NpgsqlConnectionStringBuilder], [Npgsql.NpgsqlConnection]
# Commercial:  [Devart.Data.PostgreSQL.PgSqlConnectionStringBuilder], [Devart.Data.PostgreSQL.PgSqlConnection]

      if ($null -eq $Script:pgcsb) {
         [Npgsql.NpgsqlConnectionStringBuilder] $Script:pgcsb = New-Object -TypeName 'Npgsql.NpgsqlConnectionStringBuilder'
      }

      [Boolean] $writeHostNameArray = $false

   } # Begin

   Process {

   # When $HostName is from "-HostName" parameter, each item in [String[]] $HostName list is processed separately

      foreach ($aHostName in $HostName) {

         if ($null -eq $aHostName) {
            Write-Warning -Message 'An item in the $HostName array should not be null'
            $writeHostNameArray = $true
            return
         }

         if ($null -eq $Script:pgcsb) {
            Write-Output -InputObject ([Data.Common.DbConnection] $null)
         } # if ($null -eq $Script:pgcsb)
         else { # $null -ne $Script:pgcsb

            Initialize-PostgreSQLConnectionStringBuilder -ConnectionStringBuilder $Script:pgcsb

            $Script:pgcsb['Host'] = $aHostName
               # 'Host' preferred vs. 'HostName'
               # In C#: NpgsqlConnectionStringBuilder only exposes .Host as a strongly-typed property.
               #    Trying to access builder.HostName directly in C# code will cause an error
               #    unless you use the string indexer (builder["HostName"] = "...")

         # For Redshift, the default port is 5439 rather than 5432; ServerCompatibilityMode ensures the driver handles Redshift's older underlying system tables smoothly

            if ($Redshift) {
               if ($Port -lt 0) {
                  $Script:pgcsb['Port'] = 5439
               }
               elseif ($Port -eq 5432) {
                  Write-Warning -Message "The default port for Redshift should be 5439 rather than PostgreSQL 5432."
               }
               $Script:pgcsb['ServerCompatibilityMode'] = [Npgsql.ServerCompatibilityMode]::Redshift
            }
            elseif ($Port -ge 0) {
               $Script:pgcsb['Port'] = $Port
            }

            $Script:pgcsb['Database'] = $DatabaseName

            $Script:pgcsb['Database'] = $DatabaseName

            [Management.Automation.PSCredential] $Credential = Get-CredentialForUserName -UserName $UserName -HostName $aHostName -CallStackCount $CallStackCount
            if ($null -eq $Credential) {
               return $null
            }
            $Script:pgcsb['UserName'] = $Credential.UserName
               # 'Username' preferred vs. 'UserId'
               # In C#: NpgsqlConnectionStringBuilder only exposes .Username as a strongly-typed C# property.
               #    Trying to access builder.UserId directly in C# code will cause an error
               #    unless you use the string indexer (builder["UserId"] = "...";)
            $Script:pgcsb['Password'] = $Credential.GetNetworkCredential().Password

            $Script:pgcsb['SslMode'] = [Npgsql.SslMode]::Require
            $Script:pgcsb['TrustServerCertificate'] = $true 

            [string] $connstr = $Script:pgcsb.ToString()

         # Connect to PostgreSQL instance

            [Npgsql.NpgsqlConnection] $conn = New-Object -TypeName 'Npgsql.NpgsqlConnection' ($connstr)

            [Management.Automation.CallStackFrame] $csfTry = (gcs)[0]; Try {
               [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; $conn.Open()
               if ($conn.State -ne 'Open') {
                  [String[]] $msgs = @(
                     "conn.Open() with HostName=${aHostName}"
                     "Connection.Type             = $($conn.GetType().FullName)"
                     "Connection.State            = $($conn.State)"
                     "Connection.DataSource       = $($conn.DataSource)"
                     "Connection.Database         = $($conn.Database)"
                     "Connection.ConnectionString = $($conn.ConnectionString)"
                     Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
                  )
                  Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::OpenError) -CategoryReason 'MySqlConnection.Open failed' -CategoryActivity $($MyInvocation.MyCommand.Name) -CategoryTargetName $aHostName -CategoryTargetType 'HostName'
               }
            }
            Catch {
               [Management.Automation.ErrorRecord] $er = $_
               $msgs = @(
                  "[Npgsql.NpgsqlConnection].Open() threw an error", "HostName: ${aHostName}"
                  Get-CallStackFunctionAndLocation -CallStackFrame $csfTry -CallStackCount $CallStackCount
               )
               Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
               Write-Error -ErrorRecord $er -CategoryActivity $er.CategoryInfo.Activity -CategoryTargetName $er.CategoryInfo.TargetName -CategoryTargetType $er.CategoryInfo.TargetType
            }

         # Return the Connection regardless of State 'Open' or not

            Write-Output -InputObject $conn

         } # else ($null -ne $Script:pgcsb)

      } # foreach ($aHostName in $HostName)

   } # Process

   End {

      if ($writeHostNameArray) {
         Write-Warning -Message 'Host Name List'
         [int] $i = -1
         $HostName | % {
            $i += 1
            Write-Warning -Message "HostName[${i}]: ${_}"
         }      
      }

   } # End

} # function New-PostgreSQLConnection
