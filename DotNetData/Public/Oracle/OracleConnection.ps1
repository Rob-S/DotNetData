<# DotNetData/Public/Oracle/OracleConnection.ps1
#>


[Oracle.DataAccess.Client.OracleConnectionStringBuilder] $Script:ocsb = $NULL

function New-OracleConnection {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.Common.DbConnection[]])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [String[]] $HostName,
      [Parameter(Position = 1, Mandatory = $false, ValueFromPipeline = $false)]
      [ValidateRange(-1,65535)]
      [Int] $Port = -1,
      [Parameter(Position = 2, Mandatory = $true, ValueFromPipeline = $false)]
      [String] $UserName = [NullString]::Value,
      [Parameter(Position = 3, Mandatory = $false, ValueFromPipeline = $false)]
      [String] $DatabaseName = [NullString]::Value,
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

   # Initialize script variable - ConnectionStringBuilder

      if ($null -eq $Script:ocsb) {
         [Oracle.DataAccess.Client.OracleConnectionStringBuilder] $Script:ocsb = New-Object -TypeName 'Oracle.DataAccess.Client.OracleConnectionStringBuilder'
      }

   }

   Process {

   # When $HostName is from "-HostName" parameter, each item in [String[]] $HostName list is processed separately
   # for each item, return a single connection for just one name in $queue (vs. adding all $HostName items to $queue at once)

      foreach ($aHostName in $HostName) {

         if ($null -eq $Script:ocsb) {
            Write-Output -InputObject ([Data.Common.DbConnection] $null)
         } # if ($null -eq $Script:ocsb)
         else { # $null -ne $Script:ocsb

            Initialize-OracleConnectionStringBuilder -ConnectionStringBuilder $Script:ocsb

            [string] $connstr = $Script:ocsb.ToString()

         # Connect to Oracle instance

            [Oracle.DataAccess.Client.OracleConnection] $conn = New-Object -TypeName 'Oracle.DataAccess.Client.OracleConnection' ($connstr)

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
                  Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::ConnectionError) -CategoryReason 'OracleConnection.Open failed' -CategoryTargetName $aHostName -CategoryTargetType 'HostName'
               }
               return
            } # Try
            Catch {
               [Management.Automation.ErrorRecord] $er = $_
               Write-Error -ErrorRecord $er -CategoryTargetName $aHostName -CategoryTargetType 'HostName'
            } # Catch

         # Return the Connection regardless of State 'Open' or not

            Write-Output -InputObject $conn

         } # else ($null -ne $Script:ocsb)

      } # foreach ($aHostName in $HostName)

   } # Process

   End {
   }

}
