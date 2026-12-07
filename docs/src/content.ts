export interface CommandDoc {
  name: string
  category: 'File viewing' | 'Text processing' | 'File ops' | 'System' | 'Network' | 'Archive'
  wraps: string
  flags: string
  example: string
}

export const COMMANDS: CommandDoc[] = [
  { name: 'ls', category: 'File ops', wraps: 'Get-ChildItem', flags: '-l -a -A -1 -R -h -t -rev -S -d', example: 'ls -la' },
  { name: 'grep', category: 'Text processing', wraps: 'Select-String', flags: '-i -r -n -l -c -v -w -x -o -q -E -F -m', example: 'grep -rn "TODO" ./src' },
  { name: 'cat', category: 'File viewing', wraps: 'Get-Content', flags: '-n -b -s -E -T -ShowAll', example: 'cat -n file.txt' },
  { name: 'head', category: 'File viewing', wraps: 'Get-Content -TotalCount', flags: '-n -c -q -v', example: 'head -n 5 file.log' },
  { name: 'tail', category: 'File viewing', wraps: 'Get-Content + Select-Object -Last', flags: '-n -c -q -v -f -FollowSeconds', example: 'tail -f app.log' },
  { name: 'less', category: 'File viewing', wraps: 'native less / Out-Host -Paging', flags: '-LineNumbers -IgnoreCase -ChopLongLines', example: 'cat big.log | less' },
  { name: 'more', category: 'File viewing', wraps: 'native more / Out-Host -Paging', flags: '-ClearScreen -Squeeze', example: 'more file.txt' },
  { name: 'wc', category: 'Text processing', wraps: 'Measure-Object', flags: '-l -w -c -m', example: 'wc -l *.ps1' },
  { name: 'sort', category: 'Text processing', wraps: 'Sort-Object', flags: '-r -n -u -f -k', example: 'sort -rn -k2 scores.txt' },
  { name: 'uniq', category: 'Text processing', wraps: 'adjacent dedup', flags: '-c -d -u -i', example: 'sort data.txt | uniq -c' },
  { name: 'find', category: 'File ops', wraps: 'Get-ChildItem -Recurse', flags: '-name -type -size -mtime -maxdepth -iname', example: 'find . -name "*.log" -maxdepth 2' },
  { name: 'cut', category: 'Text processing', wraps: 'field/char extraction', flags: '-d -f -c -b -s', example: "cut -d ',' -f 1,3 data.csv" },
  { name: 'sed', category: 'Text processing', wraps: 's///, d, p', flags: '-e -n', example: 'sed s/foo/bar/g file.txt' },
  { name: 'awk', category: 'Text processing', wraps: 'simplified awk', flags: '-F', example: 'ps | awk "{ print $1, $NF }"' },
  { name: 'touch', category: 'File ops', wraps: 'New-Item / timestamps', flags: '-a -m -c -d -r', example: 'touch newfile.txt' },
  { name: 'mkdir', category: 'File ops', wraps: 'New-Item -ItemType Directory', flags: '-p -v -m', example: 'mkdir -p a/b/c' },
  { name: 'rm', category: 'File ops', wraps: 'Remove-Item', flags: '-r -f -i -v', example: 'rm -rf build/' },
  { name: 'cp', category: 'File ops', wraps: 'Copy-Item', flags: '-r -f -i -v -n', example: 'cp -r src/ backup/' },
  { name: 'mv', category: 'File ops', wraps: 'Move-Item', flags: '-f -i -n -v', example: 'mv old.txt new.txt' },
  { name: 'chmod', category: 'File ops', wraps: 'UnixFileMode / icacls', flags: '-R -v -c -reference', example: 'chmod 755 deploy.sh' },
  { name: 'du', category: 'File ops', wraps: 'recursive size', flags: '-s -h -a -d -c -b', example: 'du -sh .' },
  { name: 'which', category: 'System', wraps: 'Get-Command', flags: '-a -s -v', example: 'which pwsh' },
  { name: 'env', category: 'System', wraps: 'Get-ChildItem Env:', flags: '-u -i', example: 'env | grep PATH' },
  { name: 'curl', category: 'Network', wraps: 'Invoke-WebRequest', flags: '-o -RemoteName -L -s -I -X -H -d -u', example: 'curl -o out.json api.example.com' },
  { name: 'wget', category: 'Network', wraps: 'Invoke-WebRequest', flags: '-O -q -P', example: 'wget -P ./dl https://example.com/file.zip' },
  { name: 'tar', category: 'Archive', wraps: 'native tar', flags: '-c -x -t -z -v -f -ChangeDir', example: 'tar -czf backup.tar.gz src/' },
]
