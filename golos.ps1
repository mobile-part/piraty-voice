& {
  try {
    $me = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
      Write-Host 'Запустіть PowerShell від імені адміністратора / Run PowerShell as administrator' -ForegroundColor Red; return
    }
  } catch { }
  [Net.ServicePointManager]::SecurityProtocol = 'Tls12'
  $url = 'https://raw.githubusercontent.com/mobile-part/piraty-voice/main/piraty_small.tar.gz'
  Write-Host 'Завантажую пакет з GitHub / Downloading the pack from GitHub...'
  try { $pack = (New-Object Net.WebClient).DownloadData($url) } catch { Write-Host "Не завантажилося / Download failed: $url" -ForegroundColor Red; return }
  $hash = [BitConverter]::ToString([Security.Cryptography.MD5]::Create().ComputeHash($pack)).Replace('-', '').ToLower()
  Write-Host "  $($pack.Length) bytes, md5 $hash"
  $ip = (Read-Host 'IP пилососа / Vacuum IP').Trim()
  $sec = Read-Host 'Токен / Token' -AsSecureString
  $tok = (New-Object System.Net.NetworkCredential('', $sec)).Password.Trim()
  if ($tok -notmatch '^[0-9a-fA-F]{32}$') { Write-Host 'Токен має 32 символи 0-9, a-f / The token is 32 characters 0-9, a-f' -ForegroundColor Red; return }
  [byte[]]$t = for ($i = 0; $i -lt 32; $i += 2) { [Convert]::ToByte($tok.Substring($i, 2), 16) }
  $md5 = [Security.Cryptography.MD5]::Create()
  [byte[]]$key = $md5.ComputeHash($t)
  $aes = [Security.Cryptography.Aes]::Create()
  $aes.Key = $key
  $aes.IV = $md5.ComputeHash([byte[]]($key + $t))
  $udp = New-Object System.Net.Sockets.UdpClient
  $udp.Client.ReceiveTimeout = 5000
  $udp.Connect($ip, 54321)
  $mine = $udp.Client.LocalEndPoint.Address.ToString()
  $srv = New-Object System.Net.Sockets.TcpListener([Net.IPAddress]::Any, 0)
  $srv.Start()
  $port = $srv.LocalEndpoint.Port
  $rule = $null
  try {
    $me = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    if ($me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
      $rule = New-NetFirewallRule -DisplayName 'Golos tymchasovo' -Direction Inbound -Protocol TCP -LocalPort $port -RemoteAddress $ip -Action Allow
    }
  } catch { }
  $value = '{"id":"PR","url":"http://' + $mine + ':' + $port + '/golos.tar.gz","md5":"' + $hash + '","size":' + $pack.Length + '}'
  $script:n = Get-Random -Minimum 100 -Maximum 9000
  function Ask($method, $params) {
    for ($try = 1; $try -le 4; $try++) {
      try {
        $ep = New-Object System.Net.IPEndPoint([Net.IPAddress]::Any, 0)
        while ($udp.Available) { [void]$udp.Receive([ref]$ep) }
        [byte[]]$hello = @(0x21, 0x31, 0, 0x20) + @(0xFF) * 28
        [void]$udp.Send($hello, 32)
        [byte[]]$h = $udp.Receive([ref]$ep)
        $script:n++
        $json = ConvertTo-Json -Compress -Depth 6 -InputObject @{ id = $script:n; method = $method; params = @($params) }
        [byte[]]$plain = [Text.Encoding]::UTF8.GetBytes($json) + [byte]0
        [byte[]]$enc = $aes.CreateEncryptor().TransformFinalBlock($plain, 0, $plain.Length)
        $len = $enc.Length + 32
        [byte[]]$ts = $h[12..15]
        [Array]::Reverse($ts)
        [byte[]]$ts = [BitConverter]::GetBytes([uint32]([BitConverter]::ToUInt32($ts, 0) + 1))
        [Array]::Reverse($ts)
        [byte[]]$head = @(0x21, 0x31, [Math]::Floor($len / 256), ($len % 256), 0, 0, 0, 0) + $h[8..11] + $ts
        [byte[]]$sum = $md5.ComputeHash([byte[]]($head + $t + $enc))
        [byte[]]$pkt = $head + $sum + $enc
        [void]$udp.Send($pkt, $pkt.Length)
        [byte[]]$r = $udp.Receive([ref]$ep)
        $out = $aes.CreateDecryptor().TransformFinalBlock($r, 32, $r.Length - 32)
        return ([Text.Encoding]::UTF8.GetString($out).Trim([char]0) | ConvertFrom-Json)
      } catch { $e = $_.Exception.Message }
    }
    throw "Пилосос не відповів, перевірте IP і токен / No reply from the vacuum, check the IP and token: $e"
  }
  function Serve {
    $c = $srv.AcceptTcpClient()
    $sent = 0
    try {
      $c.ReceiveTimeout = 10000; $c.SendTimeout = 60000
      $st = $c.GetStream()
      $rd = New-Object IO.StreamReader($st, [Text.Encoding]::ASCII)
      $first = $rd.ReadLine(); $from = 0
      while ($line = $rd.ReadLine()) { if ($line -match '^Range:\s*bytes=(\d+)-') { $from = [int]$Matches[1] } }
      $left = $pack.Length - $from
      if ($from) { $hd = "HTTP/1.1 206 Partial Content`r`nContent-Range: bytes $from-$($pack.Length - 1)/$($pack.Length)`r`n" } else { $hd = "HTTP/1.1 200 OK`r`n" }
      [byte[]]$hb = [Text.Encoding]::ASCII.GetBytes($hd + "Content-Type: application/gzip`r`nAccept-Ranges: bytes`r`nContent-Length: $left`r`nConnection: close`r`n`r`n")
      $st.Write($hb, 0, $hb.Length)
      if ($first -notmatch '^HEAD') {
        while ($sent -lt $left) {
          $q = [Math]::Min(32768, $left - $sent)
          $st.Write($pack, $from + $sent, $q)
          $sent += $q
        }
        $st.Flush()
      }
      Write-Host "  Передано / Sent: $($from + $sent) / $($pack.Length)"
      $script:took = $true
    } catch { Write-Host "  Обірвалося / Interrupted: $($from + $sent) / $($pack.Length)" -ForegroundColor Yellow; $script:took = $true }
    $c.Close()
  }
  function Stan {
    $r = Ask 'get_properties' @(@{ did = 'id'; siid = 7; piid = 2 }, @{ did = 'stan'; siid = 7; piid = 3 })
    ($r.result | ForEach-Object { "$($_.did) = $($_.value) ($($_.code))" }) -join '; '
  }
  try {
    Write-Host "Зараз / Now: $(Stan)"
    $a = Ask 'set_properties' @(, @{ did = 'voice'; siid = 7; piid = 4; value = $value })
    Write-Host "Відповідь / Reply: $(ConvertTo-Json -Compress -Depth 6 $a)"
    Write-Host '  Передаю файл, зачекайте / Sending the file, please wait...'
    $last = ''; $s = ''; $script:took = $false; $tries = 1
    $end = (Get-Date).AddMinutes(6); $next = (Get-Date).AddSeconds(5)
    while ((Get-Date) -lt $end) {
      if ($srv.Pending()) { Serve }
      if ((Get-Date) -ge $next) {
        $s = Stan
        if ($s -ne $last) { Write-Host "  $s"; $last = $s }
        if ($s -match 'PR.*success') { break }
        if ($s -match 'PR.*fail') {
          if ($tries -ge 8) { break }
          $tries++
          Write-Host "  Ще спроба / Retrying ($tries/8)" -ForegroundColor Yellow
          [void](Ask 'set_properties' @(, @{ did = 'voice'; siid = 7; piid = 4; value = $value }))
          $last = ''
          $end = (Get-Date).AddMinutes(6)
        }
        $next = (Get-Date).AddSeconds(5)
      }
      Start-Sleep -Milliseconds 100
    }
    if (-not $script:took) { Write-Host 'Пилосос не дістався комп''ютера: вони мають бути в одній мережі / The vacuum could not reach this computer: both must be on the same network' -ForegroundColor Yellow }
    if ($s -match 'success') { Write-Host 'Готово! Запускайте прибирання / Done! Start a cleaning' -ForegroundColor Green } else { Write-Host 'Не встановилося. Перезавантажте пилосос і повторіть / Not installed. Restart the vacuum and try again' -ForegroundColor Red }
  } catch { Write-Host $_.Exception.Message -ForegroundColor Red }
  $udp.Close(); $srv.Stop()
  if ($rule) { $rule | Remove-NetFirewallRule }
}
