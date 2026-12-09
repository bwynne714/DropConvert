$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
[xml]$layout = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        Title="DropConvert" Width="620" Height="510" MinWidth="510" MinHeight="430"
        WindowStartupLocation="CenterScreen" AllowDrop="True"
        Background="{DynamicResource Canvas}" Foreground="{DynamicResource Ink}" FontFamily="Segoe UI" FontSize="14">
    <Window.Resources>
        <Style TargetType="Button">
            <Setter Property="Background" Value="{DynamicResource Surface}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource Edge}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Foreground" Value="{DynamicResource Ink}"/>
            <Setter Property="Padding" Value="14,6"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="Surface" CornerRadius="7" BorderThickness="{TemplateBinding BorderThickness}"
                                BorderBrush="{TemplateBinding BorderBrush}" Background="{TemplateBinding Background}"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Surface" Property="Opacity" Value="0.84"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="Surface" Property="BorderBrush" Value="{DynamicResource Focus}"/>
                                <Setter TargetName="Surface" Property="BorderThickness" Value="2"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="Surface" Property="Opacity" Value="0.50"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>
    <DockPanel Margin="24">
        <StackPanel DockPanel.Dock="Top">
            <DockPanel>
                <Button Name="Theme" DockPanel.Dock="Right" Height="30" Padding="11,3" FontSize="12"
                        Content="Dark mode" VerticalAlignment="Center"
                        AutomationProperties.Name="Switch color theme"/>
                <TextBlock FontSize="28" FontWeight="SemiBold" Text="DropConvert"/>
            </DockPanel>
            <Button Name="Pick" Margin="0,16,0,16" Height="96" Background="{DynamicResource DropSurface}" BorderBrush="{DynamicResource DropEdge}"
                    AutomationProperties.Name="Drop files here or browse for files">
                <StackPanel>
                    <TextBlock Text="Drop files here" FontSize="17" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                    <TextBlock Text="or click to browse" Foreground="{DynamicResource Muted}" Margin="0,4,0,0" HorizontalAlignment="Center"/>
                </StackPanel>
            </Button>
            <DockPanel Margin="0,0,0,18" Height="34">
                <Button Name="Run" DockPanel.Dock="Right" MinWidth="98" Background="{DynamicResource Accent}" Foreground="{DynamicResource OnAccent}"
                        BorderBrush="{DynamicResource Accent}" FontWeight="SemiBold" IsEnabled="False" IsDefault="True" Content="Convert"/>
                <StackPanel Orientation="Horizontal">
                    <TextBlock VerticalAlignment="Center" Text="Save as"/>
                    <ComboBox Name="Format" Width="66" Height="32" Margin="8,0,14,0"
                              AutomationProperties.Name="Output format" Foreground="{DynamicResource Ink}"
                              Background="{DynamicResource Surface}" BorderBrush="{DynamicResource Edge}" VerticalContentAlignment="Center"/>
                    <TextBlock Name="LimitLabel" VerticalAlignment="Center" Text="Limit (MB)"/>
                    <TextBox Name="Limit" Margin="8,0,10,0" Width="56" Height="32" Padding="6,0"
                             AutomationProperties.Name="JPG size limit in MB" Foreground="{DynamicResource Ink}"
                             Background="{DynamicResource Surface}" BorderBrush="{DynamicResource Edge}" VerticalContentAlignment="Center" Text="2"/>
                    <Button Name="Clear" Content="Clear"/>
                </StackPanel>
            </DockPanel>
            <TextBlock Text="Files" FontWeight="SemiBold" Margin="0,0,0,7"/>
        </StackPanel>
        <TextBlock Name="Status" DockPanel.Dock="Bottom" Foreground="{DynamicResource Muted}" Margin="0,12,0,0"
                   TextWrapping="Wrap" Text="Copies go into Output beside each original."/>
        <Border Background="{DynamicResource Surface}" BorderBrush="{DynamicResource Edge}" BorderThickness="1" CornerRadius="7" Padding="7">
            <ListBox Name="List" Background="Transparent" BorderThickness="0" HorizontalContentAlignment="Stretch"
                     AutomationProperties.Name="Files and conversion results"/>
        </Border>
    </DockPanel>
</Window>
'@
$win = [Windows.Markup.XamlReader]::Load([Xml.XmlNodeReader]::new($layout))
foreach ($name in 'Pick','Run','Limit','List','Status','Format','LimitLabel','Clear','Theme') {
    Set-Variable $name ($win.FindName($name))
}
$queue = [Collections.Generic.List[string]]::new()
$settings = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'DropConvert'
$config = Join-Path $settings 'limit.txt'
try { if ([IO.File]::Exists($config)) { $Limit.Text = [IO.File]::ReadAllText($config) } } catch {}
$themePath = Join-Path $settings 'theme.txt'
$lightPalette = @{
    Canvas='#F4F5F3'; Ink='#192521'; Surface='#FFFFFF'; Edge='#CFD8D3'; Focus='#408272'
    DropSurface='#E6EFEA'; DropEdge='#BBCFC6'; Muted='#455A51'; Accent='#1E5245'; OnAccent='#FFFFFF'
}
$darkPalette = @{
    Canvas='#151B19'; Ink='#ECF4EF'; Surface='#222B27'; Edge='#41514A'; Focus='#7FCEB1'
    DropSurface='#233B32'; DropEdge='#4D7464'; Muted='#B1C6BB'; Accent='#85CDB1'; OnAccent='#11251C'
}
function Set-Theme([bool]$dark) {
    $script:darkMode = $dark
    $palette = if ($dark) { $darkPalette } else { $lightPalette }
    $converter = [Windows.Media.BrushConverter]::new()
    foreach ($item in $palette.GetEnumerator()) {
        $win.Resources[$item.Key] = $converter.ConvertFromString($item.Value)
    }
    $win.Resources[[Windows.SystemColors]::WindowBrushKey] = $win.Resources['Surface']
    $win.Resources[[Windows.SystemColors]::WindowTextBrushKey] = $win.Resources['Ink']
    $win.Resources[[Windows.SystemColors]::HighlightBrushKey] = $win.Resources['Accent']
    $win.Resources[[Windows.SystemColors]::HighlightTextBrushKey] = $win.Resources['OnAccent']
    $Theme.Content = if ($dark) { 'Light mode' } else { 'Dark mode' }
}
$darkAtLaunch = $false
try { if ([IO.File]::Exists($themePath)) { $darkAtLaunch = [IO.File]::ReadAllText($themePath) -eq 'dark' } } catch {}
Set-Theme $darkAtLaunch
$Theme.Add_Click({
    Set-Theme (!$script:darkMode)
    try {
        [void][IO.Directory]::CreateDirectory($settings)
        [IO.File]::WriteAllText($themePath, $(if ($script:darkMode) { 'dark' } else { 'light' }))
    } catch {}
})
function Get-Targets($path) {
    switch -Regex ([IO.Path]::GetExtension($path)) {
        '^\.(txt|rtf)$' { 'TXT'; 'RTF' }
        '^\.pdf$' { 'JPG'; 'PNG' }
        '^\.(png|jpe?g|webp|bmp|tiff?|gif)$' { 'JPG'; 'PNG'; 'BMP'; 'TIFF'; 'PDF' }
    }
}
function Update-Formats {
    $previous = $Format.SelectedItem
    $targets = @()
    if ($queue.Count) {
        $targets = @(Get-Targets $queue[0])
        foreach ($path in $queue) {
            $available = @(Get-Targets $path)
            $targets = @($targets | Where-Object { $_ -in $available })
        }
    }
    $Format.ItemsSource = [string[]]$targets
    $Format.SelectedIndex = 0
    if ($previous -in $targets) { $Format.SelectedItem = $previous }
    $Run.IsEnabled = $targets.Count -gt 0
}
$Format.Add_SelectionChanged({
    $Limit.IsEnabled = $Format.SelectedItem -eq 'JPG'
    $LimitLabel.IsEnabled = $Limit.IsEnabled
})
$Clear.Add_Click({
    $queue.Clear()
    $List.Items.Clear()
    Update-Formats
    $Status.Text = 'Copies are saved in Output beside each original.'
})
function Add-Files($paths) {
    if (!$queue.Count) { $List.Items.Clear() }
    $skipped = 0
    foreach ($path in $paths) {
        if (![IO.File]::Exists($path) -or @(Get-Targets $path).Count -eq 0) { $skipped++; continue }
        if (!$queue.Contains($path)) {
            $queue.Add($path)
            [void]$List.Items.Add([IO.Path]::GetFileName($path))
        }
    }
    Update-Formats
    $Status.Text = "$($queue.Count) queued."
    if ($skipped) { $Status.Text += " Skipped $skipped unsupported file(s)." }
    if ($queue.Count -and !$Run.IsEnabled) { $Status.Text += ' Clear the list and convert images and text separately.' }
}
$Pick.Add_Click({
    $dialog = [Microsoft.Win32.OpenFileDialog]::new()
    $dialog.Multiselect = $true
    $dialog.Filter = 'Supported files|*.png;*.jpg;*.jpeg;*.webp;*.bmp;*.gif;*.tif;*.tiff;*.pdf;*.txt;*.rtf'
    if ($dialog.ShowDialog($win)) { Add-Files $dialog.FileNames }
})
$win.Add_PreviewDragOver({
    param($sender,$e)
    $e.Effects = [Windows.DragDropEffects]::None
    if ($e.Data.GetDataPresent([Windows.DataFormats]::FileDrop)) { $e.Effects = [Windows.DragDropEffects]::Copy }
    $e.Handled = $true
})
$win.Add_PreviewDrop({
    param($sender,$e)
    if ($e.Data.GetDataPresent([Windows.DataFormats]::FileDrop)) { Add-Files ($e.Data.GetData([Windows.DataFormats]::FileDrop)) }
    $e.Handled = $true
})
function Read-Image($inputStream) {
    [Windows.Media.Imaging.BitmapDecoder]::Create($inputStream,'PreservePixelFormat','OnLoad').Frames[0]
}
function Fit-Image($source,[long]$cap,$format) {
    $orientation = 1
    try { $orientation = [int]$source.Metadata.GetQuery('/app1/ifd/{ushort=274}') } catch {}
    $w = $source.PixelWidth
    $h = $source.PixelHeight
    do {
        $visual = [Windows.Media.DrawingVisual]::new()
        $dc = $visual.RenderOpen()
        $rect = [Windows.Rect]::new(0,0,$w,$h)
        if ($format -in 'JPG','PDF','BMP') { $dc.DrawRectangle([Windows.Media.Brushes]::White,$null,$rect) }
        $dc.DrawImage($source,$rect)
        $dc.Close()
        $bitmap = [Windows.Media.Imaging.RenderTargetBitmap]::new($w,$h,96,96,[Windows.Media.PixelFormats]::Pbgra32)
        $bitmap.Render($visual)
        $pixels = $bitmap
        if ($orientation -in 2,3,4,5,6,7,8) {
            $matrices = @('','-1,0,0,1,0,0','-1,0,0,-1,0,0','1,0,0,-1,0,0','0,1,1,0,0,0','0,1,-1,0,0,0','0,-1,-1,0,0,0','0,-1,1,0,0,0')
            $matrix = [Windows.Media.Matrix]::Parse($matrices[$orientation-1])
            $pixels = [Windows.Media.Imaging.TransformedBitmap]::new($bitmap,[Windows.Media.MatrixTransform]::new($matrix))
        }
        $qualities = if ($format -eq 'JPG') { 92,85,76,65,52,40 } else { 92 }
        foreach ($quality in $qualities) {
            $encoder = switch ($format) {
                'PNG'  { [Windows.Media.Imaging.PngBitmapEncoder]::new() }
                'BMP'  { [Windows.Media.Imaging.BmpBitmapEncoder]::new() }
                'TIFF' { [Windows.Media.Imaging.TiffBitmapEncoder]::new() }
                default {
                    $jpeg = [Windows.Media.Imaging.JpegBitmapEncoder]::new()
                    $jpeg.QualityLevel = $quality
                    $jpeg
                }
            }
            $framePixels = [Windows.Media.Imaging.FormatConvertedBitmap]::new(
                $pixels, $(if ($format -in 'JPG','PDF') { [Windows.Media.PixelFormats]::Rgb24 } else { [Windows.Media.PixelFormats]::Bgra32 }), $null, 0)
            $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($framePixels))
            $stream = [IO.MemoryStream]::new()
            try {
                $encoder.Save($stream)
                if ($format -ne 'JPG' -or $stream.Length -lt $cap) {
                    return @{Bytes=$stream.ToArray(); Width=$pixels.PixelWidth; Height=$pixels.PixelHeight}
                }
            } finally { $stream.Dispose() }
        }
        if ($w -eq 1 -and $h -eq 1) { throw 'Limit too small for a JPG.' }
        $w = [Math]::Max(1,[int][Math]::Floor($w * 0.75))
        $h = [Math]::Max(1,[int][Math]::Floor($h * 0.75))
    } while ($true)
}
function Save-Copy($path,$result,$format,$suffix = '') {
    $folder = Join-Path ([IO.Path]::GetDirectoryName($path)) 'Output'
    [void][IO.Directory]::CreateDirectory($folder)
    $stem = [IO.Path]::GetFileNameWithoutExtension($path) + $suffix
    $extension = $format.ToLowerInvariant()
    $temp = Join-Path $folder ([Guid]::NewGuid().ToString() + '.tmp')
    try {
        [IO.File]::WriteAllBytes($temp,$result.Bytes)
        for ($i=1; ; $i++) {
            $name = if ($i -eq 1) { "$stem.$extension" } else { "$stem ($i).$extension" }
            $dest = Join-Path $folder $name
            try { [IO.File]::Move($temp,$dest); return $name }
            catch [IO.IOException] { if (![IO.File]::Exists($dest)) { throw } }
        }
    } finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) } }
}
function Write-Ascii($stream,$value) {
    $data = [Text.Encoding]::ASCII.GetBytes($value)
    $stream.Write($data,0,$data.Length)
}
function New-ImagePdf($image) {
    $stream = [IO.MemoryStream]::new()
    try {
        $w = $image.Width
        $h = $image.Height
        $pageWidth = [Math]::Max(1,[int]($w * [Math]::Min(1,1000.0 / [Math]::Max($w,$h))))
        $pageHeight = [Math]::Max(1,[int]($h * [Math]::Min(1,1000.0 / [Math]::Max($w,$h))))
        $draw = "q $pageWidth 0 0 $pageHeight 0 0 cm /Photo Do Q"
        $objects = @(
            '<< /Type /Catalog /Pages 2 0 R >>',
            '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
            "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $pageWidth $pageHeight] /Resources << /XObject << /Photo 4 0 R >> >> /Contents 5 0 R >>",
            "<< /Type /XObject /Subtype /Image /Width $w /Height $h /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length $($image.Bytes.Length) >>",
            "<< /Length $($draw.Length) >>`nstream`n$draw`nendstream"
        )
        Write-Ascii $stream "%PDF-1.4`n"
        $offsets = foreach ($i in 0..4) {
            $stream.Position
            Write-Ascii $stream "$($i + 1) 0 obj`n$($objects[$i])`n"
            if ($i -eq 3) {
                Write-Ascii $stream "stream`n"
                $stream.Write($image.Bytes,0,$image.Bytes.Length)
                Write-Ascii $stream "`nendstream`n"
            }
            Write-Ascii $stream "endobj`n"
        }
        $xref = $stream.Position
        Write-Ascii $stream "xref`n0 6`n0000000000 65535 f `n"
        foreach ($offset in $offsets) { Write-Ascii $stream (('{0:0000000000} 00000 n ' -f $offset) + "`n") }
        Write-Ascii $stream "trailer`n<< /Size 6 /Root 1 0 R >>`nstartxref`n$xref`n%%EOF`n"
        @{Bytes=$stream.ToArray()}
    } finally { $stream.Dispose() }
}
function Convert-Text($path,$format) {
    $document = [Windows.Documents.FlowDocument]::new()
    $range = [Windows.Documents.TextRange]::new($document.ContentStart,$document.ContentEnd)
    $inputStream = [IO.File]::OpenRead($path)
    $outputStream = [IO.MemoryStream]::new()
    try {
        if ([IO.Path]::GetExtension($path) -eq '.rtf') { $range.Load($inputStream,[Windows.DataFormats]::Rtf) }
        else {
            $reader = [IO.StreamReader]::new($inputStream)
            try { $range.Text = $reader.ReadToEnd() } finally { $reader.Dispose() }
        }
        if ($format -eq 'RTF') {
            $range.Save($outputStream,[Windows.DataFormats]::Rtf)
            return @{Bytes=$outputStream.ToArray()}
        }
        @{Bytes=[Text.Encoding]::UTF8.GetBytes($range.Text)}
    } finally { $inputStream.Dispose(); $outputStream.Dispose() }
}
function Await-Result($operation,$type) {
    $task = $asyncResult.MakeGenericMethod($type).Invoke($null,@($operation))
    $task.GetAwaiter().GetResult()
}
function Export-PdfPages($path,$format,$cap) {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $fileType = [Windows.Storage.StorageFile,Windows.Storage,ContentType=WindowsRuntime]
    $pdfType = [Windows.Data.Pdf.PdfDocument,Windows.Data.Pdf,ContentType=WindowsRuntime]
    $optionsType = [Windows.Data.Pdf.PdfPageRenderOptions,Windows.Data.Pdf,ContentType=WindowsRuntime]
    $streamType = [Windows.Storage.Streams.InMemoryRandomAccessStream,Windows.Storage.Streams,ContentType=WindowsRuntime]
    $asyncMethods = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
        $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1
    }
    $asyncResult = $asyncMethods | Where-Object { $_.IsGenericMethod -and $_.GetGenericArguments().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' }
    $asyncAction = $asyncMethods | Where-Object { !$_.IsGenericMethod }
    $file = Await-Result ($fileType::GetFileFromPathAsync($path)) $fileType
    $pdf = Await-Result ($pdfType::LoadFromFileAsync($file)) $pdfType
    for ($i=0; $i -lt $pdf.PageCount; $i++) {
        $page = $pdf.GetPage([uint32]$i)
        $nativeStream = [Activator]::CreateInstance($streamType)
        try {
            $options = [Activator]::CreateInstance($optionsType)
            if ($page.Size.Width -ge $page.Size.Height) { $options.DestinationWidth = 1800 }
            else { $options.DestinationHeight = 1800 }
            $task = $asyncAction.Invoke($null,@($page.RenderToStreamAsync($nativeStream,$options)))
            [void]$task.GetAwaiter().GetResult()
            $nativeStream.Seek(0)
            $stream = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($nativeStream)
            try { $result = Fit-Image (Read-Image $stream) $cap $format }
            finally { $stream.Dispose() }
            Show-Saved $path $result $format ('-page-{0:D3}' -f ($i+1))
        } finally { $page.Dispose(); $nativeStream.Dispose() }
    }
}
function Show-Saved($path,$result,$format,$suffix = '') {
    $name = Save-Copy $path $result $format $suffix
    $details = "$name   |   $($result.Bytes.Length) bytes"
    if ($result.Width) { $details += "   |   $($result.Width) x $($result.Height)" }
    [void]$List.Items.Add($details)
}
$Limit.IsEnabled = $false
$LimitLabel.IsEnabled = $false
$Run.Add_Click({
    $format = [string]$Format.SelectedItem
    $mb = 0.0
    if ($format -eq 'JPG' -and (![double]::TryParse($Limit.Text,[ref]$mb) -or !($mb -ge 0.001 -and $mb -le 1000))) {
        $Status.Text = 'Enter a limit from 0.001 to 1000 MB.'
        return
    }
    if ($format -eq 'JPG') {
        try { [void][IO.Directory]::CreateDirectory($settings); [IO.File]::WriteAllText($config,$Limit.Text) } catch {}
    }
    $cap = [long][Math]::Floor($mb * 1000000)
    $win.IsEnabled = $false
    $List.Items.Clear()
    $ok = 0
    try {
        foreach ($path in $queue) {
            $Status.Text = "Converting $([IO.Path]::GetFileName($path))..."
            $win.Dispatcher.Invoke([action]{},[Windows.Threading.DispatcherPriority]::Render)
            try {
                if ([IO.Path]::GetExtension($path) -eq '.pdf') {
                    Export-PdfPages $path $format $cap
                } elseif ($format -in 'TXT','RTF') {
                    Show-Saved $path (Convert-Text $path $format) $format
                } else {
                    $inputStream = [IO.File]::OpenRead($path)
                    try { $result = Fit-Image (Read-Image $inputStream) $cap $format }
                    finally { $inputStream.Dispose() }
                    if ($format -eq 'PDF') { $result = New-ImagePdf $result }
                    Show-Saved $path $result $format
                }
                $ok++
            } catch {
                [void]$List.Items.Add("$([IO.Path]::GetFileName($path)) - $($_.Exception.GetBaseException().Message)")
            }
        }
        $Status.Text = "Processed $ok of $($queue.Count) inputs. Copies are in Output."
    } finally { $queue.Clear(); $win.IsEnabled = $true; $Run.IsEnabled = $false; Update-Formats }
})
$win.Add_ContentRendered({
    if ($script:outputNoticeShown) { return }
    $script:outputNoticeShown = $true
    $message = 'Converted files go into an Output folder next to each original file.'
    [void][Windows.MessageBox]::Show($win,$message,'Where converted files go','OK','Information')
})
[void]$win.ShowDialog()
