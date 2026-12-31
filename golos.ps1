& {
  [Net.ServicePointManager]::SecurityProtocol = 'Tls12'
  $url = 'https://raw.githubusercontent.com/mobile-part/piraty-voice/main/piraty_small.tar.gz'
  Write-Host 'Перевіряю пакет на GitHub...'
  try { $pack = (New-Object Net.WebClient).DownloadData($url) } catch { Write-Host "Пакета за посиланням немає: $url" -ForegroundColor Red; return }
  $hash = [BitConverter]::ToString([Security.Cryptography.MD5]::Create().ComputeHash($pack)).Replace('-', '').ToLower()
  $value = '{"id":"PR","url":"' + $url + '","md5":"' + $hash + '","size":' + $pack.Length + '}'
  Write-Host "  $($pack.Length) байтів, md5 $hash"
  $ip = (Read-Host 'IP пилососа').Trim()
  $sec = Read-Host 'Токен (32 символи)' -AsSecureString
  $tok = (New-Object System.Net.NetworkCredential('', $sec)).Password.Trim()
  if ($tok -notmatch '^[0-9a-fA-F]{32}$') { Write-Host 'Токен має бути з 32 символів 0-9 та a-f' -ForegroundColor Red; return }
  [byte[]]$t = for ($i = 0; $i -lt 32; $i += 2) { [Convert]::ToByte($tok.Substring($i, 2), 16) }
  $md5 = [Security.Cryptography.MD5]::Create()
  [byte[]]$key = $md5.ComputeHash($t)
  $aes = [Security.Cryptography.Aes]::Create()
  $aes.Key = $key
  $aes.IV = $md5.ComputeHash([byte[]]($key + $t))
  $udp = New-Object System.Net.Sockets.UdpClient
  $udp.Client.ReceiveTimeout = 5000
  $udp.Connect($ip, 54321)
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
    throw "Пилосос не відповів: $e"
  }
  function Stan {
    $r = Ask 'get_properties' @(@{ did = 'id'; siid = 7; piid = 2 }, @{ did = 'stan'; siid = 7; piid = 3 })
    ($r.result | ForEach-Object { "$($_.did) = $($_.value) (код $($_.code))" }) -join '; '
  }
  try {
    Write-Host "Зараз: $(Stan)"
    $a = Ask 'set_properties' @(, @{ did = 'voice'; siid = 7; piid = 4; value = $value })
    Write-Host "Відповідь: $(ConvertTo-Json -Compress -Depth 6 $a)"
    $last = ''
    for ($k = 0; $k -lt 60; $k++) {
      Start-Sleep -Seconds 5
      $s = Stan
      if ($s -ne $last) { Write-Host "  $s"; $last = $s }
      if ($s -match 'success|fail') { break }
    }
    if ($s -match 'success') { Write-Host 'Готово. Запускай прибирання.' -ForegroundColor Green } else { Write-Host 'Не встановилося, голос лишився старий.' -ForegroundColor Red }
  } catch { Write-Host $_.Exception.Message -ForegroundColor Red }
  $udp.Close()
}
