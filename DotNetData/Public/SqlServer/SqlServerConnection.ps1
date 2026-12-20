<# DotNetData/Public/SqlServer/SqlServerConnection.ps1
#>


[Data.SqlClient.SqlConnectionStringBuilder] $Script:sscsb = $NULL

#[int] $Script:DefaultCommandTimeout = 300 # default is 30

function New-SqlServerConnection {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.Common.DbConnection[]])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [String[]] $HostName,
      [Parameter(Position = 1, Mandatory = $false, ValueFromPipeline = $false)]
      [ValidateRange(-1,65535)]
      [Int] $Port = -1,
      [Parameter(ParameterSetName = 'IntegratedSecurity', Position = 2, Mandatory = $true, ValueFromPipeline = $false)]
      [Switch] $IntegratedSecurity,
      [Parameter(ParameterSetName = 'UserName', Position = 2, Mandatory = $true, ValueFromPipeline = $false)]
      [String] $UserName = [NullString]::Value,
      [Parameter(Position = 3, Mandatory = $false, ValueFromPipeline = $false)]
      [String] $DatabaseName = [NullString]::Value,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [AllowNull()]
      [AllowEmptyString()]
      [String] $ApplicationName = [NullString]::Value,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [Int] $ConnectTimeout = -1,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [AllowNull()]
      [Nullable[Boolean]] $MultiSubnetFailover = $null,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [AllowNull()]
      [Management.Automation.CallStackFrame] $CallStackFrame = $NULL,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($null -eq $CallStackFrame) {
         [Management.Automation.CallStackFrame] $CallStackFrame = (gcs)[1]
      }

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Management.ManagementObject] $cs = Get-WmiObject 'Win32_ComputerSystem'
      $computerName = "$($cs.Name).$($cs.Domain)"

      if ([String]::IsNullOrEmpty($ApplicationName)) {
         $ApplicationName = $CallStackFrame.ScriptName
      }

   # Initialize script variable - ConnectionStringBuilder

      if ($null -eq $Script:sscsb) {
         [Data.SqlClient.SqlConnectionStringBuilder] $Script:sscsb = New-Object -TypeName 'Data.SqlClient.SqlConnectionStringBuilder'
      }

      [Collections.Generic.Queue[string]] $queue = New-Object -TypeName 'Collections.Generic.Queue[string]'
      [Collections.Generic.List[string]] $alreadyBeingTried = New-Object -TypeName 'Collections.Generic.List[string]'

   }

   Process {

   # When $HostName is from "-HostName" parameter, each item in [String[]] $HostName list is processed separately
   # for each item, return a single connection for just one name in $queue (vs. adding all $HostName items to $queue at once)

      foreach ($aHostName in $HostName) {

         $queue.Clear()
         $alreadyBeingTried.Clear()
         $queue.Enqueue($aHostName)
         [void] $alreadyBeingTried.Add($aHostName)

         if ($null -eq $Script:sscsb) {
            Write-Output -InputObject ([Data.Common.DbConnection] $null)
         } # if ($null -eq $Script:sscsb)
         else { # $null -ne $Script:sscsb

            while ($queue.Count -gt 0) {
               [String] $tryHostName = $queue.Dequeue()
               Write-Verbose -Message "tryHostName: ${tryHostName}"

               Initialize-SqlHostNameConnectionStringBuilder -ConnectionStringBuilder $Script:sscsb
               if ($Port -lt 0) {
                  $Script:sscsb['Data Source'] = $tryHostName
               }
               else {
                  $Script:sscsb['Data Source'] = "${tryHostName},${Port}"
               }
               if (-not [String]::IsNullOrEmpty($DatabaseName)) {
                  $Script:sscsb['Initial Catalog'] = $DatabaseName
               }
               switch -Exact ($PSCmdlet.ParameterSetName) {
                  'IntegratedSecurity' {
                     $Script:sscsb['Integrated Security'] = $true
#                     $Script:sscsb.Remove('User ID')
#                     $Script:sscsb.Remove('Password')
                  }
                  'UserName' {
                     $Script:sscsb['Integrated Security'] = $false
                     $Script:sscsb['User ID'] = $UserName
                     [Management.Automation.PSCredential] $Credential = Get-CredentialForUserName -UserName $UserName -HostName $aHostName -CallStackCount $CallStackCount
                     if ($null -eq $Credential -or [String]::IsNullOrWhiteSpace($Credential.GetNetworkCredential().Password)) {
                        Write-Error -Message "Connection for server '${tryHostName}' not created due to missing credentials for UserName '${UserName}'" -CategoryReason 'Missing credentials' -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Credentials'
                        return
                     }
                     else {
                        $Script:sscsb['User ID'] = $Credential.UserName
                        $Script:sscsb['Password'] = $Credential.GetNetworkCredential().Password
                     }
                  }
                  default {
                     Write-Error -Message "$($MyInvocation.MyCommand.Name): ParameterSetName '$($PSCmdlet.ParameterSetName)' not recognized" -CategoryReason 'Coding error in module!' -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module File'
                  }
               }

               $Script:sscsb['Application Name'] = $ApplicationName
               if ($ConnectTimeout -ne -1) {
                  $Script:sscsb['Connect Timeout'] = $ConnectTimeout
               }
#               $Script:sscsb['Workstation ID'] = [System.Net.DNS]::GetHostByName($Null).HostName
               $Script:sscsb['Workstation ID'] = $computerName

               if ($PSVersionTable.PSVersion.Major -ge 3 -and $null -ne $MultiSubnetFailover) {
                  $Script:sscsb['MultiSubnetFailover'] = $MultiSubnetFailover
               }

               [string] $connstr = $Script:sscsb.ToString()

            # Connect to SQL Server instance

               [Data.SqlClient.SqlConnection] $conn = New-Object -TypeName 'Data.SqlClient.SqlConnection' ($connstr)

               Try {
                  $conn.Open()
                  if ($conn.State -eq 'Open') {
                     if ($tryHostName -ne $aHostName) {
                        Write-Warning -Message "$($MyInvocation.MyCommand.Name): Connection with DNS Name ${tryHostName} was successful but ${aHostName} was not$([Environment]::NewLine)         SPN for ${aHostName} may be missing$([Environment]::NewLine)         Check with: setspn -Q `"MSSQLSvc/${aHostName}`"$([Environment]::NewLine)         Compare to: setspn -Q `"MSSQLSvc/${tryHostName}`""
                     }
                  }
                  else {
                     [String[]] $msgs = @(
                        "$($MyInvocation.MyCommand.Name): conn.Open() with Data Source=${server}"
                        "Connection.Type             = $($conn.GetType().FullName)"
                        "Connection.State            = $($conn.State)"
                        "Connection.DataSource       = $($conn.DataSource)"
                        "Connection.Database         = $($conn.Database)"
                        "Connection.ConnectionString = $($conn.ConnectionString)"
                     )
                     Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::OpenError) -CategoryReason 'SqlConnection.Open failed' -CategoryTargetName $tryHostName -CategoryTargetType 'HostName'
                  }
               # Return the Connection regardless of State 'Open' or not
                  Write-Output -InputObject $conn
                  return
               } # Try
               Catch {
                  [Management.Automation.ErrorRecord] $er = $_
                  Write-Error -ErrorRecord $er -CategoryTargetName $tryHostName -CategoryTargetType 'HostName'
                  if ($er.FullyQualifiedErrorId -eq 'SqlException') {
                     Write-Warning -Message "${tryHostName} HResult $('0x{0:x8}' -f $er.Exception.HResult) $($er.Exception.Message)"
                     if ($er.Exception.HResult -eq 0x80131501) {
                        # Login failed. The login is from an untrusted domain and cannot be used with Windows authentication.

                     # Check for DNS CNAME record with this $tryHostName as an alias for a canonical name
                        [Object[]] $dnsRecords = Resolve-DnsName -Name $tryHostName -Type 'CNAME' -Verbose:$false
                           # Object[ Microsoft.DnsClient.Commands.DnsRecord_PTR | Microsoft.DnsClient.Commands.DnsRecord_A ]
                        if ($null -eq $dnsRecords) {
                           Write-Warning -Message "SqlServerConnection.ps1: No CNAME DNS records for DNS name '${tryHostName}'"
                        } # if ($null -eq $dnsRecords)
                        else { # $null -ne $dnsRecords
                           Write-Verbose -Message "Resolve-DnsName -Name '${tryHostName}' -Type 'CNAME' - $($dnsRecords.Count) DNS Record(s)"
                           $dnsRecords | % {
                              $dnsRecord = $_
                              if ($dnsRecord.Section -eq 'Answer' -and $dnsRecord.Type -eq 'CNAME') {
                                 [String] $anotherToTry = $dnsRecord.NameHost
                                 if ($alreadyBeingTried -notcontains $anotherToTry) {
                                    Write-Warning -Message "$($dnsRecord.Name) is an alias in a DNS CNAME record pointing to canonical host name $($dnsRecord.NameHost)"
                                    $queue.Enqueue($anotherToTry)
                                    [void] $alreadyBeingTried.Add($anotherToTry)
                                 }
                              }
                           } # % $dnsRecords

                        # Search for any DNS alias CNAME records with this $tryHostName as the canonical name
                           # TO DO

                        # Check for alternate host name(s)
                           [Object[]] $dnsRecords = Resolve-DnsName -Name $tryHostName -Type 'A_AAAA' -Verbose:$false
                           if ($null -eq $dnsRecords) {
                              Write-Warning -Message "SqlServerConnection.ps1: No A_AAAA DNS records for DNS name '${tryHostName}'"
                           } # if ($null -eq $dnsRecords)
                           else { # $null -ne $dnsRecords
                           Write-Verbose -Message "Resolve-DnsName -Name '${tryHostName}' -Type 'A_AAAA' - $($dnsRecords.Count) DNS Record(s)"
                           $dnsRecords | % {
                              $dnsRecord = $_
                              if ($dnsRecord.Section -eq 'Answer') {
                                 if ($dnsRecord.Type -eq 'CNAME') {
                                       Write-Verbose -Message "Resolve-DnsName -Name '${anotherToTry}' -Type 'CNAME'"
                                       [Object[]] $dnsRecords2 = Resolve-DnsName -Name $anotherToTry -Type 'CNAME' -Verbose:$false
                                       $dnsRecords2 | % {
                                          $dnsRecord2 = $_
                                          if ($dnsRecord2.Section -eq 'Answer' -and $dnsRecord2.Type -eq 'CNAME') {
                                             [String] $anotherToTry2 = $dnsRecord2.Name
                                             if ($alreadyBeingTried -notcontains $anotherToTry2) {
                                                Write-Warning -Message "$($dnsRecord2.NameHost) is canonical host name in DNS CNAME record for alias $($dnsRecord2.Name)"
                                                $queue.Enqueue($anotherToTry2)
                                                [void] $alreadyBeingTried.Add($anotherToTry2)
                                             }
                                          }
                                       } # % $dnsRecords2
                                    }
                                 }
                                 elseif ('A', 'AAAA' -contains $dnsRecord.Type) {
                                 # Look up HostName in DNS
                                 # If different, it may have a DNS alias CNAME record with this $tryHostName as the canonical name
                                    Write-Verbose -Message "dnsRecord.Name: $($dnsRecord.Name) GetHostEntry('$($dnsRecord.IPAddress)')"
                                    Try {
                                       [Net.IPHostEntry] $ipHostEntry = [System.Net.Dns]::GetHostEntry($dnsRecord.IPAddress)
                                    }
                                    Catch {
                                       [Management.Automation.ErrorRecord] $er = $_
                                       Write-Verbose -Message "[System.Net.Dns]::GetHostEntry('$($dnsRecord.IPAddress)') ${er}"
                                       [Net.IPHostEntry] $ipHostEntry = $null
                                    }
                                    if ($null -ne $ipHostEntry) {
                                       [String] $anotherToTry = $ipHostEntry.HostName
                                       if ($alreadyBeingTried -notcontains $anotherToTry) {
                                       # Check to see if it is a CNAME
                                          Write-Verbose -Message "Resolve-DnsName -Name '${anotherToTry}' -Type 'CNAME'"
                                          [Object[]] $dnsRecords2 = Resolve-DnsName -Name $anotherToTry -Type 'CNAME' -Verbose:$false
                                          $dnsRecords2 | % {
                                             $dnsRecord2 = $_
                                             if ($dnsRecord2.Section -eq 'Answer' -and $dnsRecord2.Type -eq 'CNAME') {
                                                [String] $anotherToTry2 = $dnsRecord2.Name
                                                if ($alreadyBeingTried -notcontains $anotherToTry2) {
                                                   Write-Warning -Message "$($dnsRecord2.NameHost) is canonical host name in DNS CNAME record for alias $($dnsRecord2.Name)"
                                                   $queue.Enqueue($anotherToTry2)
                                                   [void] $alreadyBeingTried.Add($anotherToTry2)
                                                }
                                             }
                                          } # % $dnsRecords2
                                       # Else add it
                                          [String] $anotherToTry = $ipHostEntry.HostName
                                          if ($alreadyBeingTried -notcontains $anotherToTry) {
                                             Write-Warning -Message "Also trying HostName ${anotherToTry} from HostEntry"
                                             $queue.Enqueue($anotherToTry)
                                             [void] $alreadyBeingTried.Add($anotherToTry)
                                          }
                                       }
                                    # Check all addresses in AddressList from HostEntry
                                       $ipHostEntry.AddressList | % {
                                          $ipAddr = $_
                                          if ($ipAddr -eq '::1') {
                                             return
                                          }
                                          Write-Verbose -Message "Checking IP Address ${ipAddr}"
                                          if ($ipAddr -ne $dnsRecord.IPAddress) {
                                          }
                                       }
                                       if ($tryHostName -eq 'int.da1sans01pav.stsky.biz') {
                                          [String] $anotherToTry = 'da1sans01pav.stsky.biz'
                                          if ($alreadyBeingTried -notcontains $anotherToTry) {
                                             Write-Warning -Message "${tryHostName} is a canonical name for an alias with a DNS CNAME record ${anotherToTry}"
                                             $queue.Enqueue($anotherToTry)
                                             [void] $alreadyBeingTried.Add($anotherToTry)
                                          }
                                       }
                                    } # if ($null -ne $ipHostEntry)
                                 }
                                 else {
                                    Write-Warning -Message "Unexpected 'Answer' Type: $($dnsRecord.Type)"
                                 }
                              } # if ($dnsRecord.Section -eq 'Answer')
                           } # % $dnsRecords
                        } # else ($null -ne $dnsRecords)

                     } # if ($er.Exception.HResult -eq 0x80131501)
                  } # if ($er.FullyQualifiedErrorId -eq 'SqlException')
               } # Catch

            } # while ($queue.Count -gt 0)

         } # else ($null -ne $Script:sscsb)

      } # foreach ($aHostName in $HostName)

   } # Process

   End {
   }

}
