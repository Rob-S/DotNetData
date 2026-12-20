<# DotNetData/Public/MySQL/MySQLConnection.ps1
#>


[Boolean] $Script:firstMySqlConn = $true

$Script:mycsb = $NULL

#[int] $Script:DefaultCommandTimeout = 300 # default is 30

function New-MySqlConnection {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.Common.DbConnection[]])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [String] $HostName,
      [Parameter(Position = 1, Mandatory = $false, ValueFromPipeline = $false)]
      [ValidateRange(-1,65535)]
      [int] $Port = -1,
      [Parameter(Position = 2, Mandatory = $true, ValueFromPipeline = $false)]
      [String] $UserName = [NullString]::Value,
      [Parameter(Position = 3, Mandatory = $false, ValueFromPipeline = $false)]
      [String] $DatabaseName = 'MySQL',
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      [Management.Automation.ErrorRecord] $ex = $null
         # prevent variable from being optimized in nested scopes

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

   # Load MySql.Data.dll

      if ($Script:firstMySqlConn) {
         $firstMySqlConn = $false

         [Object] $mysqlConfig = Get-DotNetDataConfiguration -DBMS 'MySQL'

      # Load the DLL for MySQL Connector for .NET

         try {
            Import-Dll -UsingLoadWithPartialName -DllPath $mysqlConfig.DllPath
         }
         catch {
            return $null
         }

      } # if ($Script:firstMySqlConn)

   # Initialize script variable - ConnectionStringBuilder

      if ($null -eq $Script:mycsb) {
         [MySql.Data.MySqlClient.MySqlConnectionStringBuilder] $Script:mycsb = New-Object -TypeName 'MySql.Data.MySqlClient.MySqlConnectionStringBuilder'
      }

   }

   Process {

   # When $HostName is from "-HostName" parameter, each item in [String[]] $HostName list is processed separately
   # for each item, return a single connection for just one name in $queue (vs. adding all $HostName items to $queue at once)

      foreach ($aHostName in $HostName) {

         if ($null -eq $Script:mycsb) {
            Write-Output -InputObject ([Data.Common.DbConnection] $null)
         } # if ($null -eq $Script:mycsb)
         else { # $null -ne $Script:mycsb

            Initialize-MySqlConnectionStringBuilder -ConnectionStringBuilder $Script:mycsb

            $Script:mycsb['HostName'] = $HostName
            if ($Port -ge 0) {
               $Script:mycsb['Port'] = $Port
            }
            $Script:mycsb['Database'] = $DatabaseName
            $Script:mycsb['UserID'] = $UserName
            [Management.Automation.PSCredential] $Credential = Get-CredentialForUserName -UserName $UserName -HostName $aHostName -CallStackCount $CallStackCount
            if ($null -eq $Credential) {
               return $null
            }
            $Script:mycsb['UserID'] = $Credential.UserName
            $Script:mycsb['Password'] = $Credential.GetNetworkCredential().Password
            [string] $connstr = $Script:mycsb.ToString()

         # Connect to MySQL instance

            [MySql.Data.MySqlClient.MySqlConnection] $conn = New-Object -TypeName 'MySql.Data.MySqlClient.MySqlConnection' ($connstr)

            [String] $server = $connstr.Substring($connstr.IndexOf('server=') + 7, $connstr.IndexOf(';', $connstr.IndexOf('server=')) - $connstr.IndexOf('server=') - 7)
            Try {
               $conn.Open()
               if ($conn.State -ne 'Open') {
                  [String[]] $msgs = @(
                     "$($MyInvocation.MyCommand.Name): conn.Open() with Data Source=${server}"
                     "Connection.Type             = $($conn.GetType().FullName)"
                     "Connection.State            = $($conn.State)"
                     "Connection.DataSource       = $($conn.DataSource)"
                     "Connection.Database         = $($conn.Database)"
                     "Connection.ConnectionString = $($conn.ConnectionString)"
                  )
                  Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::ConnectionError) -CategoryReason 'MySqlConnection.Open failed' -CategoryTargetName $server -CategoryTargetType 'HostName'
               }
            }
            Catch {
               [Management.Automation.ErrorRecord] $er = $_
               Write-Error -ErrorRecord $er -CategoryTargetName $server -CategoryTargetType 'HostName'
            }

         # Return the Connection regardless of State 'Open' or not
            Write-Output -InputObject $conn

         } # else ($null -ne $Script:mycsb)

      } # foreach ($aHostName in $HostName)

   } # Process

   End {
   }

}
