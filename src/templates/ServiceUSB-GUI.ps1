# =====================================================================
#  ServiceUSB Studio PRO — Windows GUI (WPF Bento Cockpit + Mica Aurora)
#  Запускать через Start-GUI.bat или скомпилированный ServiceUSB-Builder.exe
# =====================================================================

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$CurrentExePath = ''
try { $CurrentExePath = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName } catch {}
$IsExeMode = ($CurrentExePath -match '\.exe$') -and (-not ($CurrentExePath -match '(powershell|pwsh)\.exe$'))

$Here = if ($PSScriptRoot) {
    $PSScriptRoot
} elseif ($MyInvocation.MyCommand.Path) {
    Split-Path -Parent $MyInvocation.MyCommand.Path
} elseif ($IsExeMode -and $CurrentExePath) {
    Split-Path -Parent $CurrentExePath
} else {
    [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\')
}
if ([string]::IsNullOrWhiteSpace($Here)) {
    $Here = (Get-Location).Path
}

Get-ChildItem $Here -Recurse -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class WinConsoleHelper {
    [DllImport("kernel32.dll")]
    public static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("dwmapi.dll")]
    public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    public static extern int SetCurrentProcessExplicitAppUserModelID(string AppID);
}
"@ -ErrorAction SilentlyContinue

try { [WinConsoleHelper]::SetCurrentProcessExplicitAppUserModelID('ServiceUSB.Studio.PRO') | Out-Null } catch {}

try {
    Add-Type -AssemblyName PresentationFramework
    Add-Type -AssemblyName PresentationCore
    Add-Type -AssemblyName WindowsBase
    Add-Type -AssemblyName System.Windows.Forms

    $CfgPath            = Join-Path $Here 'tools.json'
    $ScriptPath         = Join-Path $Here 'Build-ServiceUSB.ps1'
    $SessionPath        = Join-Path $Here 'last-session.json'
    $StatusPath         = Join-Path $Here 'live-status.json'
    $BuildLogPath       = Join-Path $Here 'build.log'
    $GuiLogPath         = Join-Path $Here 'gui.log'
    $PauseFlagPath      = Join-Path $Here 'pause.flag'
    $CancelFlagPath     = Join-Path $Here 'cancel.flag'
    $VersionMarkerPath  = Join-Path $Here '.version'
    $EmbeddedMarkerPath = Join-Path $Here '.embedded_build'
    $HandbookPath       = Join-Path $Here 'Справочник сервисника.html'

    [xml]$XAML = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="ServiceUSB Studio PRO — Сборщик флешки сервисника"
        Height="780" Width="1180" MinHeight="680" MinWidth="980"
        WindowStartupLocation="CenterScreen"
        Opacity="0"
        Foreground="#F8FAFC" FontFamily="Segoe UI">
    <Window.Triggers>
        <EventTrigger RoutedEvent="Window.Loaded">
            <BeginStoryboard>
                <Storyboard>
                    <DoubleAnimation Storyboard.TargetProperty="Opacity" From="0" To="1" Duration="0:0:0.32">
                        <DoubleAnimation.EasingFunction>
                            <CubicEase EasingMode="EaseOut"/>
                        </DoubleAnimation.EasingFunction>
                    </DoubleAnimation>
                    <DoubleAnimation Storyboard.TargetName="OrbBlue" Storyboard.TargetProperty="Opacity" From="0.58" To="1" Duration="0:0:4.5" AutoReverse="True" RepeatBehavior="Forever"/>
                    <DoubleAnimation Storyboard.TargetName="OrbCyan" Storyboard.TargetProperty="Opacity" From="0.52" To="1" Duration="0:0:5.5" BeginTime="0:0:1.2" AutoReverse="True" RepeatBehavior="Forever"/>
                    <DoubleAnimation Storyboard.TargetName="OrbTeal" Storyboard.TargetProperty="Opacity" From="0.58" To="1" Duration="0:0:6.2" BeginTime="0:0:2.1" AutoReverse="True" RepeatBehavior="Forever"/>
                </Storyboard>
            </BeginStoryboard>
        </EventTrigger>
    </Window.Triggers>
    <Window.Background>
        <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
            <GradientStop Color="#060B18" Offset="0"/>
            <GradientStop Color="#0B1733" Offset="0.52"/>
            <GradientStop Color="#09233B" Offset="1"/>
        </LinearGradientBrush>
    </Window.Background>
    <Window.Resources>
        <Style x:Key="TactileBtn" TargetType="Button">
            <Setter Property="Foreground" Value="#F1F5F9"/>
            <Setter Property="Background" Value="#BA172745"/>
            <Setter Property="BorderBrush" Value="#3D5988"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="15,8"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd"
                                Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="17"
                                RenderTransformOrigin="0.5,0.5"
                                Padding="{TemplateBinding Padding}">
                            <Border.RenderTransform>
                                <ScaleTransform x:Name="BdScale" ScaleX="1" ScaleY="1"/>
                            </Border.RenderTransform>
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#D8243A64"/>
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#60A5FA"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.86"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.42"/>
                            </Trigger>
                            <EventTrigger RoutedEvent="UIElement.MouseEnter">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1.02" Duration="0:0:0.12"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1.02" Duration="0:0:0.12"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.MouseLeave">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1" Duration="0:0:0.14"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1" Duration="0:0:0.14"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.PreviewMouseLeftButtonDown">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="0.97" Duration="0:0:0.07"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="0.97" Duration="0:0:0.07"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.PreviewMouseLeftButtonUp">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1.02" Duration="0:0:0.09"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1.02" Duration="0:0:0.09"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="PrimaryBtn" TargetType="Button" BasedOn="{StaticResource TactileBtn}">
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="BorderBrush" Value="#7DD3FC"/>
            <Setter Property="Background">
                <Setter.Value>
                    <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                        <GradientStop Color="#38BDF8" Offset="0"/>
                        <GradientStop Color="#2563EB" Offset="1"/>
                    </LinearGradientBrush>
                </Setter.Value>
            </Setter>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd"
                                Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="1"
                                CornerRadius="18"
                                RenderTransformOrigin="0.5,0.5"
                                Padding="{TemplateBinding Padding}">
                            <Border.RenderTransform>
                                <ScaleTransform x:Name="BdScale" ScaleX="1" ScaleY="1"/>
                            </Border.RenderTransform>
                            <Border.Effect>
                                <DropShadowEffect Color="#38BDF8" BlurRadius="16" ShadowDepth="0" Opacity="0.42"/>
                            </Border.Effect>
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#BAE6FD"/>
                                <Setter TargetName="Bd" Property="Opacity" Value="0.95"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.84"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.45"/>
                            </Trigger>
                            <EventTrigger RoutedEvent="UIElement.MouseEnter">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1.025" Duration="0:0:0.12"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1.025" Duration="0:0:0.12"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.MouseLeave">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1" Duration="0:0:0.14"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1" Duration="0:0:0.14"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.PreviewMouseLeftButtonDown">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="0.97" Duration="0:0:0.07"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="0.97" Duration="0:0:0.07"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.PreviewMouseLeftButtonUp">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1.025" Duration="0:0:0.09"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1.025" Duration="0:0:0.09"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="AmberBtn" TargetType="Button" BasedOn="{StaticResource TactileBtn}">
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="BorderBrush" Value="#FCD34D"/>
            <Setter Property="Background">
                <Setter.Value>
                    <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                        <GradientStop Color="#F59E0B" Offset="0"/>
                        <GradientStop Color="#D97706" Offset="1"/>
                    </LinearGradientBrush>
                </Setter.Value>
            </Setter>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd"
                                Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="1"
                                CornerRadius="18"
                                RenderTransformOrigin="0.5,0.5"
                                Padding="{TemplateBinding Padding}">
                            <Border.RenderTransform>
                                <ScaleTransform x:Name="BdScale" ScaleX="1" ScaleY="1"/>
                            </Border.RenderTransform>
                            <Border.Effect>
                                <DropShadowEffect Color="#F59E0B" BlurRadius="14" ShadowDepth="0" Opacity="0.35"/>
                            </Border.Effect>
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#FDE68A"/>
                                <Setter TargetName="Bd" Property="Opacity" Value="0.95"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.84"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.45"/>
                            </Trigger>
                            <EventTrigger RoutedEvent="UIElement.MouseEnter">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1.025" Duration="0:0:0.12"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1.025" Duration="0:0:0.12"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.MouseLeave">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1" Duration="0:0:0.14"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1" Duration="0:0:0.14"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.PreviewMouseLeftButtonDown">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="0.97" Duration="0:0:0.07"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="0.97" Duration="0:0:0.07"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.PreviewMouseLeftButtonUp">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1.025" Duration="0:0:0.09"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1.025" Duration="0:0:0.09"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="DangerBtn" TargetType="Button" BasedOn="{StaticResource TactileBtn}">
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="BorderBrush" Value="#FCA5A5"/>
            <Setter Property="Background">
                <Setter.Value>
                    <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                        <GradientStop Color="#EF4444" Offset="0"/>
                        <GradientStop Color="#B91C1C" Offset="1"/>
                    </LinearGradientBrush>
                </Setter.Value>
            </Setter>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd"
                                Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="1"
                                CornerRadius="18"
                                RenderTransformOrigin="0.5,0.5"
                                Padding="{TemplateBinding Padding}">
                            <Border.RenderTransform>
                                <ScaleTransform x:Name="BdScale" ScaleX="1" ScaleY="1"/>
                            </Border.RenderTransform>
                            <Border.Effect>
                                <DropShadowEffect Color="#EF4444" BlurRadius="14" ShadowDepth="0" Opacity="0.32"/>
                            </Border.Effect>
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#FECACA"/>
                                <Setter TargetName="Bd" Property="Opacity" Value="0.95"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.84"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.38"/>
                            </Trigger>
                            <EventTrigger RoutedEvent="UIElement.MouseEnter">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1.025" Duration="0:0:0.12"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1.025" Duration="0:0:0.12"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.MouseLeave">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1" Duration="0:0:0.14"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1" Duration="0:0:0.14"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.PreviewMouseLeftButtonDown">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="0.97" Duration="0:0:0.07"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="0.97" Duration="0:0:0.07"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.PreviewMouseLeftButtonUp">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1.025" Duration="0:0:0.09"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1.025" Duration="0:0:0.09"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="NavBtn" TargetType="Button">
            <Setter Property="Foreground" Value="#94A3B8"/>
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="BorderBrush" Value="Transparent"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="12,10"/>
            <Setter Property="Margin" Value="0,0,0,5"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd"
                                Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="1"
                                CornerRadius="11"
                                Padding="{TemplateBinding Padding}">
                            <Border.RenderTransform>
                                <TranslateTransform x:Name="NavShift" X="0" Y="0"/>
                            </Border.RenderTransform>
                            <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#401E345A"/>
                                <Setter Property="Foreground" Value="#F8FAFC"/>
                            </Trigger>
                            <EventTrigger RoutedEvent="UIElement.MouseEnter">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="NavShift" Storyboard.TargetProperty="X" To="4" Duration="0:0:0.14"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.MouseLeave">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="NavShift" Storyboard.TargetProperty="X" To="0" Duration="0:0:0.14"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="DarkCheck" TargetType="CheckBox">
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="VerticalContentAlignment" Value="Center"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="CheckBox">
                        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                            <Border x:Name="Box" Width="17" Height="17" CornerRadius="5"
                                    Background="#B8091224" BorderBrush="#476699" BorderThickness="1.2"
                                    VerticalAlignment="Center">
                                <Path x:Name="Tick" Data="M3,8.5 L6.5,12 L13.5,4.5" Stroke="#FFFFFF"
                                      StrokeThickness="2.1" StrokeStartLineCap="Round" StrokeEndLineCap="Round"
                                      Visibility="Collapsed"/>
                            </Border>
                            <ContentPresenter Margin="8,0,0,0" VerticalAlignment="Center"/>
                        </StackPanel>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsChecked" Value="True">
                                <Setter TargetName="Box" Property="Background" Value="#2563EB"/>
                                <Setter TargetName="Box" Property="BorderBrush" Value="#60A5FA"/>
                                <Setter TargetName="Tick" Property="Visibility" Value="Visible"/>
                            </Trigger>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Box" Property="BorderBrush" Value="#7DD3FC"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="ComboBoxItem">
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="Background" Value="#0E1933"/>
            <Setter Property="Padding" Value="10,7"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBoxItem">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}" CornerRadius="6" Margin="3,1">
                            <ContentPresenter/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsHighlighted" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#1E3A6A"/>
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#254C8A"/>
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="DarkCombo" TargetType="ComboBox">
            <Setter Property="Foreground" Value="#F1F5F9"/>
            <Setter Property="Background" Value="#C8091224"/>
            <Setter Property="BorderBrush" Value="#3D5988"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="10,7"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBox">
                        <Grid>
                            <ToggleButton x:Name="ToggleBtn" Focusable="False"
                                          IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}"
                                          ClickMode="Press">
                                <ToggleButton.Template>
                                    <ControlTemplate TargetType="ToggleButton">
                                        <Border x:Name="Bd" Background="#C8091224" BorderBrush="#3D5988" BorderThickness="1" CornerRadius="10">
                                            <Grid>
                                                <Grid.ColumnDefinitions>
                                                    <ColumnDefinition Width="*"/>
                                                    <ColumnDefinition Width="26"/>
                                                </Grid.ColumnDefinitions>
                                                <Path Grid.Column="1" Data="M0,0 L4,4 L8,0" Stroke="#94A3B8" StrokeThickness="1.6"
                                                      HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                            </Grid>
                                        </Border>
                                        <ControlTemplate.Triggers>
                                            <Trigger Property="IsMouseOver" Value="True">
                                                <Setter TargetName="Bd" Property="BorderBrush" Value="#60A5FA"/>
                                            </Trigger>
                                        </ControlTemplate.Triggers>
                                    </ControlTemplate>
                                </ToggleButton.Template>
                            </ToggleButton>
                            <ContentPresenter x:Name="ContentSite" IsHitTestVisible="False"
                                              Content="{TemplateBinding SelectionBoxItem}"
                                              ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}"
                                              Margin="11,7,28,7" VerticalAlignment="Center" HorizontalAlignment="Left"/>
                            <Popup x:Name="Popup" Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}"
                                   AllowsTransparency="True" Focusable="False" PopupAnimation="Fade">
                                <Border Background="#0E1933" BorderBrush="#3D5988" BorderThickness="1" CornerRadius="10"
                                        MinWidth="{TemplateBinding ActualWidth}" MaxHeight="260" Margin="0,4,0,0" Padding="2">
                                    <ScrollViewer VerticalScrollBarVisibility="Auto">
                                        <StackPanel IsItemsHost="True" KeyboardNavigation.DirectionalNavigation="Contained"/>
                                    </ScrollViewer>
                                </Border>
                            </Popup>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="GridViewColumnHeader">
            <Setter Property="Background" Value="#101D38"/>
            <Setter Property="Foreground" Value="#94A3B8"/>
            <Setter Property="BorderBrush" Value="#263B5E"/>
            <Setter Property="BorderThickness" Value="0,0,0,1"/>
            <Setter Property="Padding" Value="10,8"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="GridViewColumnHeader">
                        <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/>
                        </Border>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="ListViewItem">
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="BorderBrush" Value="#1E3050"/>
            <Setter Property="BorderThickness" Value="0,0,0,1"/>
            <Setter Property="Padding" Value="4,6"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ListViewItem">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}" Padding="{TemplateBinding Padding}">
                            <GridViewRowPresenter VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#40223C6B"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#60254D8F"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>

    <Grid ClipToBounds="True">
        <!-- Ambient Mica Aurora Glows -->
        <Ellipse x:Name="OrbBlue" Width="640" Height="640" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="-180,-220,0,0" IsHitTestVisible="False">
            <Ellipse.Fill>
                <RadialGradientBrush>
                    <GradientStop Color="#382563EB" Offset="0"/>
                    <GradientStop Color="#002563EB" Offset="1"/>
                </RadialGradientBrush>
            </Ellipse.Fill>
        </Ellipse>
        <Ellipse x:Name="OrbCyan" Width="580" Height="580" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,-160,-160,0" IsHitTestVisible="False">
            <Ellipse.Fill>
                <RadialGradientBrush>
                    <GradientStop Color="#3006B6D4" Offset="0"/>
                    <GradientStop Color="#0006B6D4" Offset="1"/>
                </RadialGradientBrush>
            </Ellipse.Fill>
        </Ellipse>
        <Ellipse x:Name="OrbTeal" Width="700" Height="420" HorizontalAlignment="Center" VerticalAlignment="Bottom" Margin="0,0,0,-180" IsHitTestVisible="False">
            <Ellipse.Fill>
                <RadialGradientBrush>
                    <GradientStop Color="#280E7490" Offset="0"/>
                    <GradientStop Color="#000E7490" Offset="1"/>
                </RadialGradientBrush>
            </Ellipse.Fill>
        </Ellipse>

        <Grid>
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="210"/>
                <ColumnDefinition Width="*"/>
            </Grid.ColumnDefinitions>

            <!-- LEFT SIDENAV RAIL -->
            <Border Grid.Column="0" Background="#B0070E20" BorderBrush="#263B5E" BorderThickness="0,0,1,0" Padding="14,18">
                <DockPanel LastChildFill="True">
                    <StackPanel DockPanel.Dock="Top" Orientation="Horizontal" Margin="4,0,0,22">
                        <Border Width="36" Height="36" CornerRadius="10" Margin="0,0,10,0" ClipToBounds="True">
                            <Border.Background>
                                <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                                    <GradientStop Color="#0E2247" Offset="0"/>
                                    <GradientStop Color="#09152E" Offset="1"/>
                                </LinearGradientBrush>
                            </Border.Background>
                            <Image x:Name="ImgSideLogo" Stretch="Uniform" RenderOptions.BitmapScalingMode="HighQuality"/>
                        </Border>
                        <StackPanel VerticalAlignment="Center">
                            <TextBlock Text="ServiceUSB" FontSize="15" FontWeight="Bold" Foreground="#F8FAFC"/>
                            <TextBlock Text="Studio PRO" FontSize="11" Foreground="#7DD3FC"/>
                        </StackPanel>
                    </StackPanel>

                    <Border DockPanel.Dock="Bottom" Background="#90101D38" BorderBrush="#2D456E" BorderThickness="1" CornerRadius="12" Padding="12">
                        <StackPanel>
                            <TextBlock Text="Выбрано в сборку" FontSize="11" Foreground="#94A3B8"/>
                            <TextBlock x:Name="LblSideCount" Text="42 из 44" FontSize="16" FontWeight="Bold" Foreground="#F8FAFC" Margin="0,3,0,1"/>
                            <TextBlock x:Name="LblSideSize" Text="38.9 ГБ" FontSize="12.5" FontWeight="SemiBold" Foreground="#38BDF8"/>
                        </StackPanel>
                    </Border>

                    <StackPanel DockPanel.Dock="Top">
                        <Button x:Name="NavOverview" Style="{StaticResource NavBtn}" Content="Обзор · Bento"/>
                        <Button x:Name="NavBuild" Style="{StaticResource NavBtn}" Content="Ход сборки"/>
                        <Button x:Name="NavCatalog" Style="{StaticResource NavBtn}" Content="Каталог программ"/>
                        <Button x:Name="NavHandbook" Style="{StaticResource NavBtn}" Content="Справочник"/>
                    </StackPanel>
                </DockPanel>
            </Border>

            <!-- MAIN CONTENT COLUMN -->
            <Grid Grid.Column="1" Margin="20,16,20,16">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>

                <!-- TOP BAR -->
                <DockPanel Grid.Row="0" Margin="0,0,0,12" LastChildFill="False">
                    <StackPanel DockPanel.Dock="Left" Orientation="Horizontal" VerticalAlignment="Center">
                        <TextBlock Text="ServiceUSB Studio" FontSize="16" FontWeight="SemiBold" Foreground="#E2E8F0"/>
                        <TextBlock Text=" · " FontSize="16" Foreground="#475569"/>
                        <TextBlock x:Name="LblPageTitle" Text="Обзор" FontSize="16" FontWeight="Bold" Foreground="#38BDF8"/>
                    </StackPanel>
                    <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                        <Border Background="#90101D38" BorderBrush="#2D456E" BorderThickness="1" CornerRadius="14" Padding="12,5" Margin="0,0,8,0">
                            <TextBlock x:Name="LblHeaderMeta" Text="42 шт. · 38.9 ГБ" FontSize="12" Foreground="#CBD5E1"/>
                        </Border>
                        <Button x:Name="BtnCheckUpdate" Style="{StaticResource TactileBtn}" Content="Обновления v__APP_VERSION__" Padding="12,6" FontSize="12" Margin="0,0,8,0"/>
                        <Button x:Name="BtnTestNotify" Style="{StaticResource TactileBtn}" Content="Тест сигнала" Padding="12,6" FontSize="12"/>
                    </StackPanel>
                </DockPanel>

                <!-- STATUS BANNERS: GITHUB UPDATE + PAUSE / RESUME -->
                <StackPanel Grid.Row="1">
                    <Border x:Name="BrdUpdate" Visibility="Collapsed" Background="#CC0C2847" BorderBrush="#38BDF8" BorderThickness="1" CornerRadius="14" Padding="14,10" Margin="0,0,0,12">
                        <Border.RenderTransform>
                            <TranslateTransform Y="0"/>
                        </Border.RenderTransform>
                        <DockPanel LastChildFill="False">
                            <StackPanel DockPanel.Dock="Left" VerticalAlignment="Center">
                                <TextBlock x:Name="LblUpdateTitle" Text="Доступна новая версия на GitHub" FontSize="13" FontWeight="Bold" Foreground="#BAE6FD"/>
                                <TextBlock x:Name="LblUpdateInfo" Text="Обновление скачается автоматически с сохранением вашего tools.json" FontSize="12" Foreground="#E0F2FE" Margin="0,2,0,0"/>
                            </StackPanel>
                            <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                                <Button x:Name="BtnDismissUpdate" Style="{StaticResource TactileBtn}" Content="Позже" Padding="12,6" Margin="0,0,8,0"/>
                                <Button x:Name="BtnApplyUpdate" Style="{StaticResource PrimaryBtn}" Content="Обновить с GitHub" Padding="14,6"/>
                            </StackPanel>
                        </DockPanel>
                    </Border>

                    <Border x:Name="BrdResume" Visibility="Collapsed" Background="#CC3B1A06" BorderBrush="#F59E0B" BorderThickness="1" CornerRadius="14" Padding="14,10" Margin="0,0,0,12">
                        <Border.RenderTransform>
                            <TranslateTransform Y="0"/>
                        </Border.RenderTransform>
                        <DockPanel LastChildFill="False">
                            <StackPanel DockPanel.Dock="Left" VerticalAlignment="Center">
                                <TextBlock Text="Найдена приостановленная сборка" FontSize="13" FontWeight="Bold" Foreground="#FDE68A"/>
                                <TextBlock x:Name="LblResumeInfo" Text="Готово к продолжению с сохранённых .part/.aria2 файлов" FontSize="12" Foreground="#FEF3C7" Margin="0,2,0,0"/>
                            </StackPanel>
                            <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                                <Button x:Name="BtnDiscardSession" Style="{StaticResource TactileBtn}" Content="Сбросить" Padding="12,6" Margin="0,0,8,0"/>
                                <Button x:Name="BtnResumeSession" Style="{StaticResource AmberBtn}" Content="Продолжить с места паузы" Padding="14,6"/>
                            </StackPanel>
                        </DockPanel>
                    </Border>
                </StackPanel>

                <!-- PAGE 1: BENTO COCKPIT -->
                <Grid x:Name="PnlOverview" Grid.Row="2" Visibility="Visible">
                    <Grid.RenderTransform>
                        <TranslateTransform Y="0"/>
                    </Grid.RenderTransform>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="1.18*"/>
                        <RowDefinition Height="1*"/>
                    </Grid.RowDefinitions>

                    <!-- ROW 1: 3 BENTO CARDS -->
                    <Grid Grid.Row="0" Margin="0,0,0,12">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="1.28*"/>
                            <ColumnDefinition Width="1*"/>
                            <ColumnDefinition Width="1.08*"/>
                        </Grid.ColumnDefinitions>

                        <!-- CARD 1: HERO READINESS + TARGET -->
                        <Border Grid.Column="0" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16" Margin="0,0,12,0">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <DockPanel Grid.Row="0" LastChildFill="False">
                                    <TextBlock DockPanel.Dock="Left" Text="Сборка флешки сервисника PRO" FontSize="12.5" FontWeight="SemiBold" Foreground="#94A3B8"/>
                                    <TextBlock DockPanel.Dock="Right" x:Name="LblHeroSize" Text="38.9 ГБ" FontSize="12.5" FontWeight="Bold" Foreground="#38BDF8"/>
                                </DockPanel>
                                <StackPanel Grid.Row="1" Orientation="Horizontal" Margin="0,6,0,6">
                                    <TextBlock x:Name="LblHeroPct" Text="61%" FontSize="36" FontWeight="Bold" Foreground="#F8FAFC" VerticalAlignment="Center"/>
                                    <StackPanel VerticalAlignment="Center" Margin="14,0,0,0">
                                        <TextBlock x:Name="LblHeroModules" Text="Активно 42 из 44 модулей" FontSize="12.5" FontWeight="SemiBold" Foreground="#E2E8F0"/>
                                        <TextBlock Text="Рекомендуемая флешка: от 64 ГБ" FontSize="11" Foreground="#94A3B8" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </StackPanel>
                                <ProgressBar x:Name="PrgCapacity" Grid.Row="2" Height="6" Minimum="0" Maximum="100" Value="61" Background="#B8081022" Foreground="#38BDF8" BorderThickness="0" Margin="0,0,0,12"/>
                                <Grid Grid.Row="3" VerticalAlignment="Bottom">
                                    <Grid.RowDefinitions>
                                        <RowDefinition Height="Auto"/>
                                        <RowDefinition Height="Auto"/>
                                    </Grid.RowDefinitions>
                                    <ComboBox x:Name="CmbMode" Grid.Row="0" Style="{StaticResource DarkCombo}" SelectedIndex="__SELECTED_INDEX__" Margin="0,0,0,8">
                                        <ComboBoxItem Content="1 — Новая флешка (Ventoy + программы)" Tag="1"/>
                                        <ComboBoxItem Content="2 — Обновить программы на флешке с Ventoy" Tag="2"/>
                                        <ComboBoxItem Content="3 — Обновить только Ventoy" Tag="3"/>
                                        <ComboBoxItem Content="4 — Скачать в папку на ПК" Tag="4"/>
                                    </ComboBox>
                                    <Grid Grid.Row="1">
                                        <Grid.ColumnDefinitions>
                                            <ColumnDefinition Width="*"/>
                                            <ColumnDefinition Width="Auto"/>
                                            <ColumnDefinition Width="Auto"/>
                                        </Grid.ColumnDefinitions>
                                        <TextBox x:Name="TxtTarget" Grid.Column="0" Text="__DEFAULT_TARGET__" Padding="10,7" Background="#C8081022" Foreground="#F8FAFC" BorderBrush="#3D5988" Margin="0,0,6,0"/>
                                        <Button x:Name="BtnRefreshDisks" Grid.Column="1" Style="{StaticResource TactileBtn}" Content="USB" Padding="11,6" FontSize="11.5" Margin="0,0,6,0"/>
                                        <Button x:Name="BtnBrowseFolder" Grid.Column="2" Style="{StaticResource TactileBtn}" Content="Папка..." Padding="11,6" FontSize="11.5"/>
                                    </Grid>
                                    <TextBlock x:Name="LblTargetTitle" Visibility="Collapsed" Text="Цель"/>
                                </Grid>
                            </Grid>
                        </Border>

                        <!-- CARD 2: WINDOWS 11 / 10 ISO & WINPE -->
                        <Border Grid.Column="1" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16" Margin="0,0,12,0">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <DockPanel Grid.Row="0" LastChildFill="False">
                                    <TextBlock DockPanel.Dock="Left" Text="Windows 11/10 ISO" FontSize="14.5" FontWeight="Bold" Foreground="#F8FAFC"/>
                                    <TextBlock DockPanel.Dock="Right" Text="Fido + aria2c" FontSize="11" FontWeight="SemiBold" Foreground="#38BDF8" VerticalAlignment="Center"/>
                                </DockPanel>
                                <TextBlock Grid.Row="1" Text="Прямая автозагрузка образов и WinPE" FontSize="11.5" Foreground="#94A3B8" Margin="0,2,0,10"/>
                                <StackPanel Grid.Row="2" VerticalAlignment="Center">
                                    <Border Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="0,0,0,7">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="5.7 ГБ" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                                            <CheckBox x:Name="ChkWin11" Style="{StaticResource DarkCheck}" Content="Windows 11" FontSize="12.5" FontWeight="SemiBold"/>
                                        </DockPanel>
                                    </Border>
                                    <Border Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="0,0,0,7">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="5.0 ГБ" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                                            <CheckBox x:Name="ChkWin10" Style="{StaticResource DarkCheck}" Content="Windows 10" FontSize="12.5" FontWeight="SemiBold"/>
                                        </DockPanel>
                                    </Border>
                                    <Border Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="0,0,0,7">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="4.3 ГБ" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                                            <CheckBox x:Name="ChkStrelec" Style="{StaticResource DarkCheck}" Content="Sergei Strelec WinPE" FontSize="12.5" FontWeight="SemiBold"/>
                                        </DockPanel>
                                    </Border>
                                    <Border Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="10" Padding="10,8">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="3.1 ГБ" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                                            <CheckBox x:Name="ChkHirens" Style="{StaticResource DarkCheck}" Content="Hiren's BootCD PE" FontSize="12.5" FontWeight="SemiBold"/>
                                        </DockPanel>
                                    </Border>
                                </StackPanel>
                            </Grid>
                        </Border>

                        <!-- CARD 3: OFFICE 2021 / 2024 OFFLINE -->
                        <Border Grid.Column="2" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                    <RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>
                                <DockPanel Grid.Row="0" LastChildFill="False">
                                    <TextBlock DockPanel.Dock="Left" Text="Office 2021 / 2024 Офлайн" FontSize="14.5" FontWeight="Bold" Foreground="#F8FAFC"/>
                                    <TextBlock DockPanel.Dock="Right" Text="ODT x64" FontSize="11" FontWeight="SemiBold" Foreground="#FBBF24" VerticalAlignment="Center"/>
                                </DockPanel>
                                <TextBlock Grid.Row="1" Text="Полный автономный кэш + Установить_Офлайн.cmd" FontSize="11.5" Foreground="#94A3B8" Margin="0,2,0,12"/>
                                <StackPanel Grid.Row="2" VerticalAlignment="Center">
                                    <Border Background="#502D1A08" BorderBrush="#92400E" BorderThickness="1" CornerRadius="12" Padding="12,11" Margin="0,0,0,10">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="2.9 ГБ" FontSize="12" FontWeight="Bold" Foreground="#FDE68A" VerticalAlignment="Center"/>
                                            <StackPanel>
                                                <CheckBox x:Name="ChkOffice2021" Style="{StaticResource DarkCheck}" Content="Office 2021 LTSC (Офлайн)" FontSize="12.5" FontWeight="Bold"/>
                                                <TextBlock Text="ProPlus2021Volume · ru-ru" FontSize="11" Foreground="#94A3B8" Margin="25,3,0,0"/>
                                            </StackPanel>
                                        </DockPanel>
                                    </Border>
                                    <Border Background="#502D1A08" BorderBrush="#92400E" BorderThickness="1" CornerRadius="12" Padding="12,11">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="3.1 ГБ" FontSize="12" FontWeight="Bold" Foreground="#FDE68A" VerticalAlignment="Center"/>
                                            <StackPanel>
                                                <CheckBox x:Name="ChkOffice2024" Style="{StaticResource DarkCheck}" Content="Office 2024 LTSC (Офлайн)" FontSize="12.5" FontWeight="Bold"/>
                                                <TextBlock Text="ProPlus2024Volume · ru-ru" FontSize="11" Foreground="#94A3B8" Margin="25,3,0,0"/>
                                            </StackPanel>
                                        </DockPanel>
                                    </Border>
                                </StackPanel>
                                <TextBlock Grid.Row="3" Text="Word, Excel, PowerPoint, Outlook без сети у клиента." FontSize="11" Foreground="#94A3B8" Margin="0,10,0,0"/>
                            </Grid>
                        </Border>
                    </Grid>

                    <!-- ROW 2: 3 BENTO CARDS -->
                    <Grid Grid.Row="1">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="1*"/>
                            <ColumnDefinition Width="1*"/>
                            <ColumnDefinition Width="1*"/>
                        </Grid.ColumnDefinitions>

                        <!-- CARD 4: SDI / SDIO DRIVERPACKS -->
                        <Border Grid.Column="0" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16" Margin="0,0,12,0">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                    <RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>
                                <DockPanel Grid.Row="0" LastChildFill="False">
                                    <TextBlock DockPanel.Dock="Left" Text="Драйверпаки SDI / SDIO" FontSize="14.5" FontWeight="Bold" Foreground="#F8FAFC"/>
                                    <TextBlock x:Name="LblDriverSize" DockPanel.Dock="Right" Text="+4.5 ГБ" FontSize="12" FontWeight="Bold" Foreground="#38BDF8" VerticalAlignment="Center"/>
                                </DockPanel>
                                <TextBlock Grid.Row="1" Text="Автоподкачка без ручных кликов в окне" FontSize="11.5" Foreground="#94A3B8" Margin="0,2,0,12"/>
                                <StackPanel Grid.Row="2" VerticalAlignment="Center">
                                    <TextBlock Text="Режим автоподкачки" FontSize="11" Foreground="#94A3B8" Margin="0,0,0,6"/>
                                    <ComboBox x:Name="CmbDriverPreset" Style="{StaticResource DarkCombo}">
                                        <ComboBoxItem Content="Сеть и базовый минимум (~4.5 ГБ)" Tag="network_essential"/>
                                        <ComboBoxItem Content="Выбранные категории" Tag="custom"/>
                                        <ComboBoxItem Content="Только для текущего ПК" Tag="missing_this_pc"/>
                                        <ComboBoxItem Content="Только индексы (~120 МБ)" Tag="indexes_only"/>
                                        <ComboBoxItem Content="Полный офлайн-пак (~42 ГБ)" Tag="full"/>
                                        <ComboBoxItem Content="Без паков (только оболочка)" Tag="none"/>
                                    </ComboBox>
                                    <TextBlock Text="Скорость загрузки (потоки aria2c)" FontSize="11" Foreground="#94A3B8" Margin="0,10,0,5"/>
                                    <ComboBox x:Name="CmbStreams" Style="{StaticResource DarkCombo}">
                                        <ComboBoxItem Content="3 потока (базовый)" Tag="3"/>
                                        <ComboBoxItem Content="4 потока (умеренный)" Tag="4"/>
                                        <ComboBoxItem Content="6 потоков (сбалансированный)" Tag="6"/>
                                        <ComboBoxItem Content="8 потоков (быстрый, рек.)" Tag="8"/>
                                        <ComboBoxItem Content="12 потоков (широкий канал)" Tag="12"/>
                                        <ComboBoxItem Content="16 потоков (максимум)" Tag="16"/>
                                    </ComboBox>
                                </StackPanel>
                                <DockPanel Grid.Row="3" Margin="0,10,0,0" LastChildFill="False">
                                    <TextBlock x:Name="LblDriverEngine" DockPanel.Dock="Left" Text="Движок: SDIO" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                                    <Button x:Name="BtnGoCatalog" DockPanel.Dock="Right" Style="{StaticResource TactileBtn}" Content="Каталог (44)" Padding="12,5" FontSize="11.5"/>
                                </DockPanel>
                            </Grid>
                        </Border>

                        <!-- CARD 5: HANDBOOK + NOTIFICATIONS -->
                        <Border Grid.Column="1" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16" Margin="0,0,12,0">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                    <RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>
                                <TextBlock Grid.Row="0" Text="Справочник и уведомления" FontSize="14.5" FontWeight="Bold" Foreground="#F8FAFC"/>
                                <TextBlock Grid.Row="1" Text="Офлайн-база ремонта и оповещения о готовности" FontSize="11.5" Foreground="#94A3B8" Margin="0,2,0,10"/>
                                <StackPanel Grid.Row="2" VerticalAlignment="Center">
                                    <Button x:Name="BtnHandbookCard" Style="{StaticResource TactileBtn}" HorizontalContentAlignment="Left" Padding="12,9" Margin="0,0,0,9">
                                        <StackPanel>
                                            <TextBlock Text="Справочник сервисника.html →" FontSize="12.5" FontWeight="Bold" Foreground="#7DD3FC"/>
                                            <TextBlock Text="BSOD, SMART, перегрев, вирусы, Office" FontSize="11" Foreground="#94A3B8" Margin="0,1,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Border Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="10" Padding="10,8">
                                        <StackPanel>
                                            <CheckBox x:Name="ChkNotifyToast" Style="{StaticResource DarkCheck}" Content="Windows Toast при завершении" FontSize="12" Margin="0,0,0,6"/>
                                            <CheckBox x:Name="ChkNotifySound" Style="{StaticResource DarkCheck}" Content="Звуковой сигнал готовности" FontSize="12"/>
                                        </StackPanel>
                                    </Border>
                                </StackPanel>
                                <TextBlock x:Name="LblNotifyChannels" Grid.Row="3" Text="Каналы: Toast + Звук" FontSize="11" Foreground="#94A3B8" Margin="0,8,0,0"/>
                            </Grid>
                        </Border>

                        <!-- CARD 6: COMPACT BUILD STATUS (подробный ход сборки — на странице «Ход сборки») -->
                        <Border Grid.Column="2" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                    <RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>
                                <DockPanel Grid.Row="0" LastChildFill="False">
                                    <TextBlock DockPanel.Dock="Left" Text="Ход сборки" FontSize="14.5" FontWeight="Bold" Foreground="#F8FAFC" VerticalAlignment="Center"/>
                                    <TextBlock x:Name="LblMiniPct" DockPanel.Dock="Right" Text="0%" FontSize="22" FontWeight="Bold" Foreground="#38BDF8" VerticalAlignment="Center"/>
                                </DockPanel>
                                <StackPanel Grid.Row="1" VerticalAlignment="Center">
                                    <ProgressBar x:Name="PrgMini" Height="6" Minimum="0" Maximum="100" Value="0" Background="#B8081022" Foreground="#38BDF8" BorderThickness="0" Margin="0,0,0,10"/>
                                    <TextBlock x:Name="LblMiniStatus" Text="Готов к запуску. Скорость, графики сети и записи на диск — на странице «Ход сборки»." FontSize="11.5" Foreground="#94A3B8" TextWrapping="Wrap" TextTrimming="CharacterEllipsis" MaxHeight="64"/>
                                </StackPanel>
                                <Button x:Name="BtnOpenBuildPage" Grid.Row="2" Style="{StaticResource TactileBtn}" Content="Открыть ход сборки" HorizontalAlignment="Left" Padding="14,7" FontSize="11.5"/>
                            </Grid>
                        </Border>
                    </Grid>
                </Grid>

                <!-- PAGE: BUILD PROGRESS (кольцо, этапы, графики сети и записи на диск, журнал) -->
                <Grid x:Name="PnlBuild" Grid.Row="2" Visibility="Collapsed">
                    <Grid.RenderTransform>
                        <TranslateTransform Y="0"/>
                    </Grid.RenderTransform>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*" MinHeight="142"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>

                    <!-- HERO: кольцо общего прогресса + текущий модуль -->
                    <Border Grid.Row="0" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="20,14">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="186"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>
                            <Grid Grid.Column="0" Width="176" Height="176" HorizontalAlignment="Center" VerticalAlignment="Center">
                                <Ellipse Width="150" Height="150" HorizontalAlignment="Center" VerticalAlignment="Center" Stroke="#1B2B52" StrokeThickness="12"/>
                                <Path x:Name="RingArc" Width="150" Height="150" HorizontalAlignment="Center" VerticalAlignment="Center" Stretch="None" Stroke="#38BDF8" StrokeThickness="12" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                                <Ellipse x:Name="RingSpin" Width="172" Height="172" HorizontalAlignment="Center" VerticalAlignment="Center" Stroke="#7DD3FC" StrokeThickness="2.4" StrokeDashArray="0.4 7.0" StrokeDashCap="Round" Opacity="0" RenderTransformOrigin="0.5,0.5">
                                    <Ellipse.RenderTransform>
                                        <RotateTransform x:Name="RingSpinRot" Angle="0"/>
                                    </Ellipse.RenderTransform>
                                </Ellipse>
                                <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center">
                                    <TextBlock x:Name="LblProgressPct" Text="0%" FontSize="34" FontWeight="Bold" Foreground="#F8FAFC" HorizontalAlignment="Center"/>
                                    <TextBlock Text="общий прогресс" FontSize="10.5" Foreground="#94A3B8" HorizontalAlignment="Center"/>
                                </StackPanel>
                            </Grid>

                            <StackPanel x:Name="BrdCurrentOp" Grid.Column="1" VerticalAlignment="Center">
                                <DockPanel LastChildFill="True">
                                    <TextBlock x:Name="LblItemPct" DockPanel.Dock="Right" Text="0%" FontSize="18" FontWeight="Bold" Foreground="#7DD3FC" Margin="10,0,0,0" VerticalAlignment="Center"/>
                                    <Grid DockPanel.Dock="Left" Width="20" Height="20" Margin="0,0,8,0" VerticalAlignment="Center">
                                        <Ellipse x:Name="ElpStageHalo" Width="8" Height="8" Fill="#38BDF8" Opacity="0" HorizontalAlignment="Center" VerticalAlignment="Center" RenderTransformOrigin="0.5,0.5">
                                            <Ellipse.RenderTransform>
                                                <ScaleTransform x:Name="ElpHaloScale" ScaleX="1" ScaleY="1"/>
                                            </Ellipse.RenderTransform>
                                        </Ellipse>
                                        <Ellipse x:Name="ElpStagePulse" Width="8" Height="8" Fill="#38BDF8" Opacity="0.65" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Grid>
                                    <TextBlock x:Name="LblCurrentApp" Text="Текущий модуль: ожидание" FontSize="19" FontWeight="Bold" Foreground="#F8FAFC" TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
                                </DockPanel>
                                <TextBlock x:Name="LblCurrentStats" Text="Нажмите «Запустить сборку»" FontSize="12.5" Foreground="#7DD3FC" TextTrimming="CharacterEllipsis" Margin="0,5,0,10"/>
                                <Grid Height="8" ClipToBounds="True">
                                    <ProgressBar x:Name="PrgItem" Height="8" Minimum="0" Maximum="100" Value="0" Background="#B8060D1D" Foreground="#22D3EE" BorderThickness="0"/>
                                    <Border x:Name="RectSweep" Width="76" Height="8" HorizontalAlignment="Left" Visibility="Collapsed" IsHitTestVisible="False">
                                        <Border.RenderTransform>
                                            <TranslateTransform x:Name="SweepShift" X="-80"/>
                                        </Border.RenderTransform>
                                        <Border.Background>
                                            <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                                                <GradientStop Color="#00FFFFFF" Offset="0"/>
                                                <GradientStop Color="#88E0F2FE" Offset="0.5"/>
                                                <GradientStop Color="#00FFFFFF" Offset="1"/>
                                            </LinearGradientBrush>
                                        </Border.Background>
                                    </Border>
                                </Grid>
                                <Grid Margin="0,12,0,0">
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="*"/>
                                    </Grid.ColumnDefinitions>
                                    <Border x:Name="StgPrepare" Grid.Column="0" Background="#700B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="8" Padding="4,4" Margin="0,0,5,0">
                                        <TextBlock x:Name="TxtStgPrepare" Text="1. Поиск" FontSize="10.5" FontWeight="SemiBold" Foreground="#94A3B8" HorizontalAlignment="Center"/>
                                    </Border>
                                    <Border x:Name="StgDownload" Grid.Column="1" Background="#700B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="8" Padding="4,4" Margin="0,0,5,0">
                                        <TextBlock x:Name="TxtStgDownload" Text="2. Скачка" FontSize="10.5" FontWeight="SemiBold" Foreground="#94A3B8" HorizontalAlignment="Center"/>
                                    </Border>
                                    <Border x:Name="StgExtract" Grid.Column="2" Background="#700B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="8" Padding="4,4" Margin="0,0,5,0">
                                        <TextBlock x:Name="TxtStgExtract" Text="3. Установка" FontSize="10.5" FontWeight="SemiBold" Foreground="#94A3B8" HorizontalAlignment="Center"/>
                                    </Border>
                                    <Border x:Name="StgDone" Grid.Column="3" Background="#700B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="8" Padding="4,4">
                                        <TextBlock x:Name="TxtStgDone" Text="4. Готово" FontSize="10.5" FontWeight="SemiBold" Foreground="#94A3B8" HorizontalAlignment="Center"/>
                                    </Border>
                                </Grid>
                                <TextBlock x:Name="LblProgressTask" Text="При паузе все .part/.aria2 файлы сохраняются." FontSize="11" Foreground="#94A3B8" TextTrimming="CharacterEllipsis" Margin="0,9,0,0"/>
                                <Border x:Name="BrdBuildError" Visibility="Collapsed" Background="#90450A0A" BorderBrush="#EF4444" BorderThickness="1" CornerRadius="8" Padding="9,5" Margin="0,6,0,0">
                                    <TextBlock x:Name="LblBuildError" Text="" FontSize="11" Foreground="#FECACA" TextWrapping="Wrap" TextTrimming="CharacterEllipsis" MaxHeight="36"/>
                                </Border>
                                <ProgressBar x:Name="PrgBuild" Visibility="Collapsed" Height="4" Minimum="0" Maximum="100" Value="0"/>
                            </StackPanel>
                        </Grid>
                    </Border>

                    <!-- ГРАФИКИ: сеть и запись на диск -->
                    <Grid Grid.Row="1" Margin="0,10,0,0">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        <Border Grid.Column="0" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="14,10" Margin="0,0,6,0">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <DockPanel Grid.Row="0" LastChildFill="False">
                                    <StackPanel DockPanel.Dock="Left">
                                        <TextBlock Text="Загрузка из сети" FontSize="12" FontWeight="SemiBold" Foreground="#94A3B8"/>
                                        <TextBlock x:Name="LblNetNow" Text="0.0 МБ/с" FontSize="22" FontWeight="Bold" Foreground="#22D3EE"/>
                                    </StackPanel>
                                    <TextBlock x:Name="LblNetPeak" DockPanel.Dock="Right" Text="пик 0.0" FontSize="11" Foreground="#64748B" VerticalAlignment="Top" Margin="0,3,0,0"/>
                                </DockPanel>
                                <Border Grid.Row="1" Margin="0,6,0,0" MinHeight="64" Background="#85081122" BorderBrush="#203559" BorderThickness="1" CornerRadius="10" ClipToBounds="True">
                                    <Grid>
                                        <Grid IsHitTestVisible="False" Margin="0,6,0,4">
                                            <Grid.RowDefinitions>
                                                <RowDefinition Height="*"/>
                                                <RowDefinition Height="*"/>
                                                <RowDefinition Height="*"/>
                                            </Grid.RowDefinitions>
                                            <Border Grid.Row="0" BorderBrush="#1A38BDF8" BorderThickness="0,1,0,0"/>
                                            <Border Grid.Row="1" BorderBrush="#1438BDF8" BorderThickness="0,1,0,0"/>
                                            <Border Grid.Row="2" BorderBrush="#1A38BDF8" BorderThickness="0,1,0,1"/>
                                        </Grid>
                                        <Canvas x:Name="CnvNet" ClipToBounds="True">
                                            <Polygon x:Name="PolyNetFill">
                                                <Polygon.Fill>
                                                    <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
                                                        <GradientStop Color="#6622D3EE" Offset="0"/>
                                                        <GradientStop Color="#0522D3EE" Offset="1"/>
                                                    </LinearGradientBrush>
                                                </Polygon.Fill>
                                            </Polygon>
                                            <Polyline x:Name="PolyNetLine" Stroke="#22D3EE" StrokeThickness="2" StrokeLineJoin="Round"/>
                                        </Canvas>
                                    </Grid>
                                </Border>
                            </Grid>
                        </Border>
                        <Border Grid.Column="1" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="14,10" Margin="6,0,0,0">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <DockPanel Grid.Row="0" LastChildFill="False">
                                    <StackPanel DockPanel.Dock="Left">
                                        <TextBlock x:Name="LblDiskTitle" Text="Запись на диск / флешку" FontSize="12" FontWeight="SemiBold" Foreground="#94A3B8"/>
                                        <TextBlock x:Name="LblDiskNow" Text="0.0 МБ/с" FontSize="22" FontWeight="Bold" Foreground="#34D399"/>
                                    </StackPanel>
                                    <TextBlock x:Name="LblDiskPeak" DockPanel.Dock="Right" Text="пик 0.0" FontSize="11" Foreground="#64748B" VerticalAlignment="Top" Margin="0,3,0,0"/>
                                </DockPanel>
                                <Border Grid.Row="1" Margin="0,6,0,0" MinHeight="64" Background="#85081122" BorderBrush="#203559" BorderThickness="1" CornerRadius="10" ClipToBounds="True">
                                    <Grid>
                                        <Grid IsHitTestVisible="False" Margin="0,6,0,4">
                                            <Grid.RowDefinitions>
                                                <RowDefinition Height="*"/>
                                                <RowDefinition Height="*"/>
                                                <RowDefinition Height="*"/>
                                            </Grid.RowDefinitions>
                                            <Border Grid.Row="0" BorderBrush="#1A34D399" BorderThickness="0,1,0,0"/>
                                            <Border Grid.Row="1" BorderBrush="#1434D399" BorderThickness="0,1,0,0"/>
                                            <Border Grid.Row="2" BorderBrush="#1A34D399" BorderThickness="0,1,0,1"/>
                                        </Grid>
                                        <Canvas x:Name="CnvDisk" ClipToBounds="True">
                                            <Polygon x:Name="PolyDiskFill">
                                                <Polygon.Fill>
                                                    <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
                                                        <GradientStop Color="#6634D399" Offset="0"/>
                                                        <GradientStop Color="#0534D399" Offset="1"/>
                                                    </LinearGradientBrush>
                                                </Polygon.Fill>
                                            </Polygon>
                                            <Polyline x:Name="PolyDiskLine" Stroke="#34D399" StrokeThickness="2" StrokeLineJoin="Round"/>
                                        </Canvas>
                                    </Grid>
                                </Border>
                            </Grid>
                        </Border>
                    </Grid>

                    <!-- ЖУРНАЛ (свёрнут по умолчанию) -->
                    <Expander x:Name="ExpBuildLog" Grid.Row="2" Header="Журнал сборки" Foreground="#CBD5E1" IsExpanded="False" Margin="0,8,0,0">
                        <Grid Margin="0,6,0,0">
                            <RichTextBox x:Name="TxtBuildLog" Height="150" IsReadOnly="True" VerticalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="11.5" Background="#D0070E20" Foreground="#CBD5E1" BorderBrush="#283F66" Padding="8">
                                <RichTextBox.Resources>
                                    <Style TargetType="Paragraph"><Setter Property="Margin" Value="0,1,0,1"/></Style>
                                </RichTextBox.Resources>
                            </RichTextBox>
                            <Button x:Name="BtnOpenLog" Style="{StaticResource TactileBtn}" Content="Открыть лог" Padding="10,4" FontSize="11" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,6,22,0"/>
                        </Grid>
                    </Expander>
                </Grid>

                <!-- PAGE 2: FULL TOOL CATALOG -->
                <Border x:Name="PnlCatalog" Grid.Row="2" Visibility="Collapsed" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16">
                    <Border.RenderTransform>
                        <TranslateTransform Y="0"/>
                    </Border.RenderTransform>
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>
                        <DockPanel Grid.Row="0" Margin="0,0,0,12" LastChildFill="False">
                            <StackPanel DockPanel.Dock="Left" Orientation="Horizontal" VerticalAlignment="Center">
                                <TextBlock Text="Каталог программ (tools.json)" FontSize="15" FontWeight="Bold" Foreground="#F8FAFC" VerticalAlignment="Center" Margin="0,0,14,0"/>
                                <TextBox x:Name="TxtSearch" Width="250" Padding="10,6" Background="#C8081022" Foreground="#F8FAFC" BorderBrush="#3D5988" Margin="0,0,10,0"/>
                                <CheckBox x:Name="ChkOnlyEnabled" Style="{StaticResource DarkCheck}" Content="Только включённые" FontSize="12"/>
                            </StackPanel>
                            <TextBlock DockPanel.Dock="Right" Text="Все изменения сохраняются при нажатии «Сохранить» или «Запустить сборку»" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                        </DockPanel>
                        <ListView x:Name="LstTools" Grid.Row="1" Background="#B8081022" Foreground="#E2E8F0" BorderBrush="#2D456E" BorderThickness="1">
                            <ListView.View>
                                <GridView>
                                    <GridViewColumn Header="Вкл" Width="54">
                                        <GridViewColumn.CellTemplate>
                                            <DataTemplate>
                                                <CheckBox Style="{StaticResource DarkCheck}" IsChecked="{Binding enabled, Mode=TwoWay}"/>
                                            </DataTemplate>
                                        </GridViewColumn.CellTemplate>
                                    </GridViewColumn>
                                    <GridViewColumn Header="Название" Width="320" DisplayMemberBinding="{Binding name}"/>
                                    <GridViewColumn Header="Движок" Width="115" DisplayMemberBinding="{Binding type}"/>
                                    <GridViewColumn Header="Папка назначения" Width="320" DisplayMemberBinding="{Binding folder}"/>
                                </GridView>
                            </ListView.View>
                        </ListView>
                    </Grid>
                </Border>

                <!-- PAGE 3: BUILT-IN HANDBOOK PREVIEW -->
                <Border x:Name="PnlHandbook" Grid.Row="2" Visibility="Collapsed" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="18">
                    <Border.RenderTransform>
                        <TranslateTransform Y="0"/>
                    </Border.RenderTransform>
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>
                        <DockPanel Grid.Row="0" Margin="0,0,0,14" LastChildFill="False">
                            <StackPanel DockPanel.Dock="Left">
                                <TextBlock Text="Справочник сервисника — диагностика и ремонт ПК" FontSize="17" FontWeight="Bold" Foreground="#F8FAFC"/>
                                <TextBlock Text="Автономное приложение «Справочник сервисника.html» автоматически копируется в корень флешки и работает без интернета." FontSize="12" Foreground="#94A3B8" Margin="0,2,0,0"/>
                            </StackPanel>
                            <Button x:Name="BtnOpenHandbookFull" DockPanel.Dock="Right" Style="{StaticResource PrimaryBtn}" Content="Открыть полный справочник" Padding="18,9"/>
                        </DockPanel>
                        <Grid Grid.Row="1">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>
                            <Grid.RowDefinitions>
                                <RowDefinition Height="*"/>
                                <RowDefinition Height="*"/>
                            </Grid.RowDefinitions>
                            <Border Grid.Row="0" Grid.Column="0" Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="12" Padding="14" Margin="0,0,10,10">
                                <StackPanel>
                                    <TextBlock Text="1. Синие экраны (BSOD) и сбои" FontSize="14" FontWeight="Bold" Foreground="#7DD3FC"/>
                                    <TextBlock Text="BlueScreenView / WhoCrashed -> дамп памяти -> проверка ОЗУ в Memtest86+ (ISO\Memory) -> стресс-тест CPU/БП в OCCT + HWiNFO64." FontSize="12" Foreground="#CBD5E1" TextWrapping="Wrap" Margin="0,6,0,0"/>
                                </StackPanel>
                            </Border>
                            <Border Grid.Row="0" Grid.Column="1" Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="12" Padding="14" Margin="0,0,0,10">
                                <StackPanel>
                                    <TextBlock Text="2. Диски, SMART и восстановление" FontSize="14" FontWeight="Bold" Foreground="#7DD3FC"/>
                                    <TextBlock Text="CrystalDiskInfo (переназначенные сектора, температура) -> Victoria / DMDE -> клонирование проблемного диска через Rescuezilla или Clonezilla." FontSize="12" Foreground="#CBD5E1" TextWrapping="Wrap" Margin="0,6,0,0"/>
                                </StackPanel>
                            </Border>
                            <Border Grid.Row="1" Grid.Column="0" Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="12" Padding="14" Margin="0,0,10,0">
                                <StackPanel>
                                    <TextBlock Text="3. Перегрев и артефакты видеокарты" FontSize="14" FontWeight="Bold" Foreground="#7DD3FC"/>
                                    <TextBlock Text="DDU (полное удаление драйвера в безопасном режиме) -> проверка в GPU-Z + FurMark + HWiNFO (HotSpot, просадки +12V)." FontSize="12" Foreground="#CBD5E1" TextWrapping="Wrap" Margin="0,6,0,0"/>
                                </StackPanel>
                            </Border>
                            <Border Grid.Row="1" Grid.Column="1" Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="12" Padding="14">
                                <StackPanel>
                                    <TextBlock Text="4. Установка ОС, драйверов и Office" FontSize="14" FontWeight="Bold" Foreground="#7DD3FC"/>
                                    <TextBlock Text="Загрузка через Ventoy (Windows 11/10 ISO) -> автоподбор драйверов через SDIO/SDI без интернета -> Office 2021/2024 через Установить_Офлайн.cmd." FontSize="12" Foreground="#CBD5E1" TextWrapping="Wrap" Margin="0,6,0,0"/>
                                </StackPanel>
                            </Border>
                        </Grid>
                    </Grid>
                </Border>

                <!-- FLOATING BOTTOM DOCK -->
                <Border Grid.Row="3" HorizontalAlignment="Center" Background="#CC0B152B" BorderBrush="#3D5988" BorderThickness="1" CornerRadius="22" Padding="10,8" Margin="0,14,0,0">
                    <Border.Effect>
                        <DropShadowEffect Color="#000000" BlurRadius="24" ShadowDepth="6" Opacity="0.55"/>
                    </Border.Effect>
                    <StackPanel Orientation="Horizontal">
                        <Button x:Name="BtnRun" Style="{StaticResource PrimaryBtn}" Content="Запустить сборку" Padding="18,9" Margin="0,0,8,0"/>
                        <Button x:Name="BtnPause" Style="{StaticResource AmberBtn}" Content="Пауза" Padding="15,9" Margin="0,0,8,0" IsEnabled="False"/>
                        <Button x:Name="BtnCancel" Style="{StaticResource DangerBtn}" Content="Отмена" Padding="15,9" Margin="0,0,8,0" IsEnabled="False"/>
                        <Button x:Name="BtnOpenHandbook" Style="{StaticResource TactileBtn}" Content="Справочник" Padding="14,9" Margin="0,0,8,0"/>
                        <Button x:Name="BtnOpenFolder" Style="{StaticResource TactileBtn}" Content="Открыть папку" Padding="14,9" Margin="0,0,8,0"/>
                        <Button x:Name="BtnSave" Style="{StaticResource TactileBtn}" Content="Сохранить" Padding="14,9"/>
                    </StackPanel>
                </Border>
            </Grid>
        </Grid>
    </Grid>
</Window>
"@

    $Reader = New-Object System.Xml.XmlNodeReader $XAML
    $Window = [Windows.Markup.XamlReader]::Load($Reader)

    # Встроенная современная Fluent-иконка приложения (шапка окна, диалоги и панель задач)
    $IconPngBase64 = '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'
    try {
        $iconBytes = [Convert]::FromBase64String($IconPngBase64)
        $iconMs = New-Object System.IO.MemoryStream(,$iconBytes)
        $iconDec = [System.Windows.Media.Imaging.BitmapDecoder]::Create($iconMs, [System.Windows.Media.Imaging.BitmapCreateOptions]::PreservePixelFormat, [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
        $iconFrame = $iconDec.Frames[0]
        $Window.Icon = $iconFrame
        $imgSide = $Window.FindName('ImgSideLogo')
        if ($imgSide -ne $null) { $imgSide.Source = $iconFrame }
    } catch {}

    # Тёмная строка заголовка Windows 10/11 + скрытие консольного окна
    $Window.Add_SourceInitialized({
        try {
            $hwnd = (New-Object System.Windows.Interop.WindowInteropHelper $Window).Handle
            $dark = 1
            [WinConsoleHelper]::DwmSetWindowAttribute($hwnd, 20, [ref]$dark, 4) | Out-Null
            [WinConsoleHelper]::DwmSetWindowAttribute($hwnd, 19, [ref]$dark, 4) | Out-Null
        } catch {}
    })

    try {
        $consolePtr = [WinConsoleHelper]::GetConsoleWindow()
        if ($consolePtr -ne [IntPtr]::Zero) {
            [WinConsoleHelper]::ShowWindow($consolePtr, 0) | Out-Null
        }
    } catch {}

    $NavOverview       = $Window.FindName('NavOverview')
    $NavCatalog        = $Window.FindName('NavCatalog')
    $NavHandbook       = $Window.FindName('NavHandbook')
    $PnlOverview       = $Window.FindName('PnlOverview')
    $PnlCatalog        = $Window.FindName('PnlCatalog')
    $PnlHandbook       = $Window.FindName('PnlHandbook')
    $LblPageTitle      = $Window.FindName('LblPageTitle')
    $LblSideCount      = $Window.FindName('LblSideCount')
    $LblSideSize       = $Window.FindName('LblSideSize')
    $LblHeaderMeta     = $Window.FindName('LblHeaderMeta')

    $CmbMode           = $Window.FindName('CmbMode')
    $TxtTarget         = $Window.FindName('TxtTarget')
    $LblTargetTitle    = $Window.FindName('LblTargetTitle')
    $LblHeroPct        = $Window.FindName('LblHeroPct')
    $LblHeroModules    = $Window.FindName('LblHeroModules')
    $LblHeroSize       = $Window.FindName('LblHeroSize')
    $PrgCapacity       = $Window.FindName('PrgCapacity')

    $ChkWin11          = $Window.FindName('ChkWin11')
    $ChkWin10          = $Window.FindName('ChkWin10')
    $ChkStrelec        = $Window.FindName('ChkStrelec')
    $ChkHirens         = $Window.FindName('ChkHirens')
    $ChkOffice2021     = $Window.FindName('ChkOffice2021')
    $ChkOffice2024     = $Window.FindName('ChkOffice2024')

    $CmbDriverPreset   = $Window.FindName('CmbDriverPreset')
    $CmbStreams        = $Window.FindName('CmbStreams')
    $LblDriverSize     = $Window.FindName('LblDriverSize')
    $LblDriverEngine   = $Window.FindName('LblDriverEngine')
    $BtnGoCatalog      = $Window.FindName('BtnGoCatalog')
    $BtnHandbookCard   = $Window.FindName('BtnHandbookCard')
    $ChkNotifyToast    = $Window.FindName('ChkNotifyToast')
    $ChkNotifySound    = $Window.FindName('ChkNotifySound')
    $LblNotifyChannels = $Window.FindName('LblNotifyChannels')

    $TxtSearch         = $Window.FindName('TxtSearch')
    $ChkOnlyEnabled    = $Window.FindName('ChkOnlyEnabled')
    $LstTools          = $Window.FindName('LstTools')
    $BrdResume         = $Window.FindName('BrdResume')
    $LblResumeInfo     = $Window.FindName('LblResumeInfo')
    $BtnResumeSession  = $Window.FindName('BtnResumeSession')
    $BtnDiscardSession = $Window.FindName('BtnDiscardSession')
    $BtnRefreshDisks   = $Window.FindName('BtnRefreshDisks')
    $BtnBrowseFolder   = $Window.FindName('BtnBrowseFolder')
    $BtnOpenFolder     = $Window.FindName('BtnOpenFolder')
    $BtnOpenHandbook   = $Window.FindName('BtnOpenHandbook')
    $BtnOpenHandbookFull = $Window.FindName('BtnOpenHandbookFull')
    $BtnSave           = $Window.FindName('BtnSave')
    $BtnPause          = $Window.FindName('BtnPause')
    $BtnCancel         = $Window.FindName('BtnCancel')
    $BtnRun            = $Window.FindName('BtnRun')
    $BtnOpenLog        = $Window.FindName('BtnOpenLog')
    $BtnTestNotify     = $Window.FindName('BtnTestNotify')
    $BtnCheckUpdate    = $Window.FindName('BtnCheckUpdate')
    $BrdUpdate         = $Window.FindName('BrdUpdate')
    $LblUpdateTitle    = $Window.FindName('LblUpdateTitle')
    $LblUpdateInfo     = $Window.FindName('LblUpdateInfo')
    $BtnApplyUpdate    = $Window.FindName('BtnApplyUpdate')
    $BtnDismissUpdate  = $Window.FindName('BtnDismissUpdate')
    $PrgBuild          = $Window.FindName('PrgBuild')
    $PrgItem           = $Window.FindName('PrgItem')
    $RectSweep         = $Window.FindName('RectSweep')
    $SweepShift        = $Window.FindName('SweepShift')
    $ElpStagePulse     = $Window.FindName('ElpStagePulse')
    $ElpStageHalo      = $Window.FindName('ElpStageHalo')
    $ElpHaloScale      = $Window.FindName('ElpHaloScale')
    $StgPrepare        = $Window.FindName('StgPrepare')
    $StgDownload       = $Window.FindName('StgDownload')
    $StgExtract        = $Window.FindName('StgExtract')
    $StgDone           = $Window.FindName('StgDone')
    $TxtStgPrepare     = $Window.FindName('TxtStgPrepare')
    $TxtStgDownload    = $Window.FindName('TxtStgDownload')
    $TxtStgExtract     = $Window.FindName('TxtStgExtract')
    $TxtStgDone        = $Window.FindName('TxtStgDone')
    $LblCurrentApp     = $Window.FindName('LblCurrentApp')
    $LblCurrentStats   = $Window.FindName('LblCurrentStats')
    $LblItemPct        = $Window.FindName('LblItemPct')
    $BrdBuildError     = $Window.FindName('BrdBuildError')
    $LblBuildError     = $Window.FindName('LblBuildError')
    $LblProgressTask   = $Window.FindName('LblProgressTask')
    $LblProgressPct    = $Window.FindName('LblProgressPct')
    $TxtBuildLog       = $Window.FindName('TxtBuildLog')
    $NavBuild          = $Window.FindName('NavBuild')
    $PnlBuild          = $Window.FindName('PnlBuild')
    $RingArc           = $Window.FindName('RingArc')
    $RingSpin          = $Window.FindName('RingSpin')
    $RingSpinRot       = $Window.FindName('RingSpinRot')
    $LblMiniPct        = $Window.FindName('LblMiniPct')
    $PrgMini           = $Window.FindName('PrgMini')
    $LblMiniStatus     = $Window.FindName('LblMiniStatus')
    $BtnOpenBuildPage  = $Window.FindName('BtnOpenBuildPage')
    $CnvNet            = $Window.FindName('CnvNet')
    $PolyNetFill       = $Window.FindName('PolyNetFill')
    $PolyNetLine       = $Window.FindName('PolyNetLine')
    $LblNetNow         = $Window.FindName('LblNetNow')
    $LblNetPeak        = $Window.FindName('LblNetPeak')
    $CnvDisk           = $Window.FindName('CnvDisk')
    $PolyDiskFill      = $Window.FindName('PolyDiskFill')
    $PolyDiskLine      = $Window.FindName('PolyDiskLine')
    $LblDiskNow        = $Window.FindName('LblDiskNow')
    $LblDiskPeak       = $Window.FindName('LblDiskPeak')
    $LblDiskTitle      = $Window.FindName('LblDiskTitle')

    $cfg = Get-Content $CfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $script:IsSyncingUi = $false
    $script:BuildProcess = $null
    $script:OutTask = $null
    $script:ErrTask = $null
    $script:SavedSession = $null
    $script:AnimActive = $false
    $script:CancelRequestedAt = $null
    $script:LocalAppVersion = '__APP_VERSION__'
    if ($cfg.updates -and $cfg.updates.app_version) {
        $script:LocalAppVersion = [string]$cfg.updates.app_version
    }
    $script:DefaultGithubRepo = '__GITHUB_REPO__'
    $script:PendingUpdateAssetUrl = ''
    $script:PendingUpdateAssetName = ''
    $script:PendingUpdateChecksumsUrl = ''
    $script:PendingUpdateTag = ''
    $script:PendingUpdateSha = ''
    $script:LocalBuildSha = ''
    if (Test-Path $VersionMarkerPath) {
        try {
            $vFile = (Get-Content $VersionMarkerPath -Raw -Encoding UTF8).Trim()
            if ($vFile -and $vFile -ne 'dev') { $script:LocalBuildSha = $vFile }
        } catch {}
    }
    if (-not $script:LocalBuildSha -and $env:SUSB_BUILD_ID -and $env:SUSB_BUILD_ID -ne 'dev') {
        $script:LocalBuildSha = $env:SUSB_BUILD_ID.Trim()
    }
    if (-not $script:LocalBuildSha -and (Test-Path $EmbeddedMarkerPath)) {
        try {
            $emb = (Get-Content $EmbeddedMarkerPath -Raw -Encoding UTF8).Trim()
            if ($emb -and $emb -ne 'dev') { $script:LocalBuildSha = $emb }
        } catch {}
    }
    $script:ExeLauncherPath = ''
    if ($env:SUSB_EXE_PATH -and (Test-Path $env:SUSB_EXE_PATH)) {
        $script:ExeLauncherPath = $env:SUSB_EXE_PATH
    }
    $BtnCheckUpdate.Content = "Обновления v$($script:LocalAppVersion)"

    function Invoke-PanelReveal($el, $slideY = 10) {
        if (-not $el) { return }
        try {
            $ease = New-Object System.Windows.Media.Animation.CubicEase
            $ease.EasingMode = [System.Windows.Media.Animation.EasingMode]::EaseOut
            $dur = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(220))
            $opAnim = New-Object System.Windows.Media.Animation.DoubleAnimation -ArgumentList ([double]0.15), ([double]1.0), $dur
            $opAnim.EasingFunction = $ease
            $el.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $opAnim)
            if ($el.RenderTransform -is [System.Windows.Media.TranslateTransform]) {
                $yAnim = New-Object System.Windows.Media.Animation.DoubleAnimation -ArgumentList ([double]$slideY), ([double]0.0), $dur
                $yAnim.EasingFunction = $ease
                $el.RenderTransform.BeginAnimation([System.Windows.Media.TranslateTransform]::YProperty, $yAnim)
            }
        } catch {}
    }

    function Set-DownloadAnim($enabled) {
        if ($script:AnimActive -eq [bool]$enabled) { return }
        $script:AnimActive = [bool]$enabled
        try {
            if ($enabled) {
                $haloEase = New-Object System.Windows.Media.Animation.CubicEase
                $haloEase.EasingMode = [System.Windows.Media.Animation.EasingMode]::EaseOut
                $haloDur = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(1250))

                if ($ElpHaloScale -ne $null) {
                    $scaleAnim = New-Object System.Windows.Media.Animation.DoubleAnimation
                    $scaleAnim.From = 1.0; $scaleAnim.To = 2.0
                    $scaleAnim.Duration = $haloDur
                    $scaleAnim.EasingFunction = $haloEase
                    $scaleAnim.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
                    $ElpHaloScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleXProperty, $scaleAnim)
                    $ElpHaloScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleYProperty, $scaleAnim)
                }
                if ($ElpStageHalo -ne $null) {
                    $haloOp = New-Object System.Windows.Media.Animation.DoubleAnimation
                    $haloOp.From = 0.72; $haloOp.To = 0.0
                    $haloOp.Duration = $haloDur
                    $haloOp.EasingFunction = $haloEase
                    $haloOp.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
                    $ElpStageHalo.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $haloOp)
                }

                $pulse = New-Object System.Windows.Media.Animation.DoubleAnimation
                $pulse.From = 1.0; $pulse.To = 0.45
                $pulse.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(720))
                $pulse.AutoReverse = $true
                $pulse.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
                $ElpStagePulse.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $pulse)

                $RingSpin.Opacity = 0.9
                $spin = New-Object System.Windows.Media.Animation.DoubleAnimation
                $spin.From = 0.0; $spin.To = 360.0
                $spin.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(5200))
                $spin.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
                $RingSpinRot.BeginAnimation([System.Windows.Media.RotateTransform]::AngleProperty, $spin)

                $RectSweep.Visibility = [System.Windows.Visibility]::Visible
                $barW = if ($PrgItem.ActualWidth -gt 40) { [double]$PrgItem.ActualWidth + 90.0 } else { 480.0 }
                $sweepEase = New-Object System.Windows.Media.Animation.SineEase
                $sweepEase.EasingMode = [System.Windows.Media.Animation.EasingMode]::EaseInOut
                $sweep = New-Object System.Windows.Media.Animation.DoubleAnimation
                $sweep.From = -90.0; $sweep.To = $barW
                $sweep.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(1250))
                $sweep.EasingFunction = $sweepEase
                $sweep.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
                $SweepShift.BeginAnimation([System.Windows.Media.TranslateTransform]::XProperty, $sweep)
            } else {
                if ($ElpHaloScale -ne $null) {
                    $ElpHaloScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleXProperty, $null)
                    $ElpHaloScale.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleYProperty, $null)
                    $ElpHaloScale.ScaleX = 1.0; $ElpHaloScale.ScaleY = 1.0
                }
                if ($ElpStageHalo -ne $null) {
                    $ElpStageHalo.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
                    $ElpStageHalo.Opacity = 0.0
                }
                $ElpStagePulse.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
                $ElpStagePulse.Opacity = 0.65
                $RingSpinRot.BeginAnimation([System.Windows.Media.RotateTransform]::AngleProperty, $null)
                $RingSpin.Opacity = 0
                $SweepShift.BeginAnimation([System.Windows.Media.TranslateTransform]::XProperty, $null)
                $RectSweep.Visibility = [System.Windows.Visibility]::Collapsed
            }
        } catch {}
    }

    function Update-StagePills($stage, $state) {
        try {
            $bc = New-Object System.Windows.Media.BrushConverter
            $bgIdle = $bc.ConvertFromString('#700B162C'); $bdIdle = $bc.ConvertFromString('#283F66'); $fgIdle = $bc.ConvertFromString('#94A3B8')
            $bgAct  = $bc.ConvertFromString('#3838BDF8'); $bdAct  = $bc.ConvertFromString('#38BDF8'); $fgAct  = $bc.ConvertFromString('#E0F2FE')
            $bgDone = $bc.ConvertFromString('#3010B981'); $bdDone = $bc.ConvertFromString('#34D399'); $fgDone = $bc.ConvertFromString('#A7F3D0')
            $bgWarn = $bc.ConvertFromString('#34F59E0B'); $bdWarn = $bc.ConvertFromString('#FBBF24'); $fgWarn = $bc.ConvertFromString('#FDE68A')
            $bgErr  = $bc.ConvertFromString('#38EF4444'); $bdErr  = $bc.ConvertFromString('#F87171'); $fgErr  = $bc.ConvertFromString('#FECACA')

            $pills = @(
                @($StgPrepare,  $TxtStgPrepare,  0),
                @($StgDownload, $TxtStgDownload, 1),
                @($StgExtract,  $TxtStgExtract,  2),
                @($StgDone,     $TxtStgDone,     3)
            )
            $activeIdx = 0
            switch ($stage) {
                'prepare'   { $activeIdx = 0 }
                'download'  { $activeIdx = 1 }
                'extract'   { $activeIdx = 2 }
                'install'   { $activeIdx = 2 }
                'drivers'   { $activeIdx = 2 }
                'completed' { $activeIdx = 3 }
                default     { $activeIdx = 0 }
            }

            foreach ($p in $pills) {
                $b = $p[0]; $t = $p[1]; $idx = $p[2]
                if ($state -eq 'completed') {
                    $b.Background = $bgDone; $b.BorderBrush = $bdDone; $t.Foreground = $fgDone
                } elseif ($state -eq 'error' -or $state -eq 'cancelled') {
                    if ($idx -eq $activeIdx) { $b.Background = $bgErr; $b.BorderBrush = $bdErr; $t.Foreground = $fgErr }
                    else { $b.Background = $bgIdle; $b.BorderBrush = $bdIdle; $t.Foreground = $fgIdle }
                } elseif ($state -eq 'paused') {
                    if ($idx -lt $activeIdx) { $b.Background = $bgDone; $b.BorderBrush = $bdDone; $t.Foreground = $fgDone }
                    elseif ($idx -eq $activeIdx) { $b.Background = $bgWarn; $b.BorderBrush = $bdWarn; $t.Foreground = $fgWarn }
                    else { $b.Background = $bgIdle; $b.BorderBrush = $bdIdle; $t.Foreground = $fgIdle }
                } else {
                    if ($idx -lt $activeIdx) { $b.Background = $bgDone; $b.BorderBrush = $bdDone; $t.Foreground = $fgDone }
                    elseif ($idx -eq $activeIdx) { $b.Background = $bgAct; $b.BorderBrush = $bdAct; $t.Foreground = $fgAct }
                    else { $b.Background = $bgIdle; $b.BorderBrush = $bdIdle; $t.Foreground = $fgIdle }
                }
            }
            $dotHex = if ($state -eq 'completed') { '#34D399' }
                      elseif ($state -eq 'error' -or $state -eq 'cancelled') { '#F87171' }
                      elseif ($state -eq 'paused') { '#FBBF24' }
                      else { '#38BDF8' }
            $dotBrush = $bc.ConvertFromString($dotHex)
            $ElpStagePulse.Fill = $dotBrush
            if ($ElpStageHalo -ne $null) { $ElpStageHalo.Fill = $dotBrush }
        } catch {}
    }

    function Set-ActiveNav($tabName) {
        $PnlOverview.Visibility = if ($tabName -eq 'overview') { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
        $PnlCatalog.Visibility  = if ($tabName -eq 'catalog') { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
        $PnlHandbook.Visibility = if ($tabName -eq 'handbook') { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
        $PnlBuild.Visibility    = if ($tabName -eq 'build') { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }

        $activePanel = if ($tabName -eq 'overview') { $PnlOverview } elseif ($tabName -eq 'build') { $PnlBuild } elseif ($tabName -eq 'catalog') { $PnlCatalog } else { $PnlHandbook }
        Invoke-PanelReveal $activePanel 10

        $titleMap = @{ 'overview' = 'Обзор'; 'build' = 'Ход сборки'; 'catalog' = 'Каталог программ'; 'handbook' = 'Справочник сервисника' }
        $LblPageTitle.Text = $titleMap[$tabName]

        $bc = New-Object System.Windows.Media.BrushConverter
        $activeBg = $bc.ConvertFromString('#3038BDF8')
        $activeBd = $bc.ConvertFromString('#7038BDF8')
        $activeFg = $bc.ConvertFromString('#FFFFFF')
        $idleBg   = [System.Windows.Media.Brushes]::Transparent
        $idleBd   = [System.Windows.Media.Brushes]::Transparent
        $idleFg   = $bc.ConvertFromString('#94A3B8')

        foreach ($pair in @(
            @($NavOverview, 'overview'),
            @($NavBuild,    'build'),
            @($NavCatalog,  'catalog'),
            @($NavHandbook, 'handbook')
        )) {
            $b = $pair[0]
            if ($pair[1] -eq $tabName) {
                $b.Background = $activeBg; $b.BorderBrush = $activeBd; $b.Foreground = $activeFg
            } else {
                $b.Background = $idleBg; $b.BorderBrush = $idleBd; $b.Foreground = $idleFg
            }
        }
    }

    function Find-ToolByName($pattern) {
        return ($cfg.tools | Where-Object { $_.name -like $pattern } | Select-Object -First 1)
    }

    function Get-DriverPackMb {
        $p = if ($cfg.driver_packs -and $cfg.driver_packs.preset) { $cfg.driver_packs.preset } else { 'network_essential' }
        switch ($p) {
            'network_essential' { return 4600 }
            'custom'            { return 4600 }
            'missing_this_pc'   { return 1800 }
            'indexes_only'      { return 120 }
            'full'              { return 43000 }
            default             { return 0 }
        }
    }

    function Format-SizeRu($mbVal) {
        if ($mbVal -ge 1024) {
            return ('{0:N1} ГБ' -f ($mbVal / 1024))
        }
        return ('{0} МБ' -f [int]$mbVal)
    }

    function Refresh-CatalogList {
        $q = if ($TxtSearch.Text) { $TxtSearch.Text.Trim().ToLower() } else { '' }
        $onlyOn = [bool]$ChkOnlyEnabled.IsChecked
        $items = @($cfg.tools | Where-Object {
            $okEn = if ($onlyOn) { [bool]$_.enabled } else { $true }
            $okQ = if ($q) {
                ($_.name.ToLower().Contains($q)) -or ($_.folder.ToLower().Contains($q)) -or ($_.type.ToLower().Contains($q))
            } else { $true }
            $okEn -and $okQ
        })
        $LstTools.ItemsSource = $items
    }

    function Update-CockpitStats {
        $script:IsSyncingUi = $true
        try {
            $totalCount = @($cfg.tools).Count
            $enabledTools = @($cfg.tools | Where-Object { $_.enabled })
            $enabledCount = $enabledTools.Count
            $toolsMb = 0
            foreach ($t in $enabledTools) {
                if ($t.size_mb) { $toolsMb += [double]$t.size_mb } else { $toolsMb += 30 }
            }
            $dpMb = Get-DriverPackMb
            $totalMb = $toolsMb + $dpMb
            $sizeText = Format-SizeRu $totalMb
            $fillPct = [int][Math]::Min(100, [Math]::Round(($totalMb / 65536) * 100))

            $LblHeroPct.Text = "$fillPct%"
            $LblHeroModules.Text = "Активно $enabledCount из $totalCount модулей"
            $LblHeroSize.Text = $sizeText
            $PrgCapacity.Value = $fillPct
            $LblSideCount.Text = "$enabledCount из $totalCount"
            $LblSideSize.Text = $sizeText
            $LblHeaderMeta.Text = "$enabledCount шт. · $sizeText"
            $LblDriverSize.Text = '+' + (Format-SizeRu $dpMb)
            $BtnGoCatalog.Content = "Каталог ($totalCount)"

            $dpEng = if ($cfg.driver_packs -and $cfg.driver_packs.engine) { $cfg.driver_packs.engine.ToUpper() } else { 'SDIO' }
            $LblDriverEngine.Text = "Движок: $dpEng"

            $tW11 = Find-ToolByName 'Windows 11*'
            $tW10 = Find-ToolByName 'Windows 10*'
            $tStr = Find-ToolByName '*Strelec*'
            $tHir = Find-ToolByName '*Hiren*'
            $tO21 = Find-ToolByName '*Office 2021*'
            $tO24 = Find-ToolByName '*Office 2024*'

            if ($tW11) { $ChkWin11.IsChecked = [bool]$tW11.enabled }
            if ($tW10) { $ChkWin10.IsChecked = [bool]$tW10.enabled }
            if ($tStr) { $ChkStrelec.IsChecked = [bool]$tStr.enabled }
            if ($tHir) { $ChkHirens.IsChecked = [bool]$tHir.enabled }
            if ($tO21) { $ChkOffice2021.IsChecked = [bool]$tO21.enabled }
            if ($tO24) { $ChkOffice2024.IsChecked = [bool]$tO24.enabled }

            if ($cfg.driver_packs -and $cfg.driver_packs.preset) {
                for ($idx = 0; $idx -lt $CmbDriverPreset.Items.Count; $idx++) {
                    if ($CmbDriverPreset.Items[$idx].Tag -eq $cfg.driver_packs.preset) {
                        $CmbDriverPreset.SelectedIndex = $idx
                        break
                    }
                }
            }

            $curStreams = if ($cfg.engine -and $cfg.engine.parallel_streams) { [string]$cfg.engine.parallel_streams } else { '8' }
            $matchedStream = $false
            for ($idx = 0; $idx -lt $CmbStreams.Items.Count; $idx++) {
                if ([string]$CmbStreams.Items[$idx].Tag -eq $curStreams) {
                    $CmbStreams.SelectedIndex = $idx
                    $matchedStream = $true
                    break
                }
            }
            if (-not $matchedStream) { $CmbStreams.SelectedIndex = 3 }

            if ($cfg.notifications) {
                $ChkNotifyToast.IsChecked = [bool]$cfg.notifications.windows_toast
                $ChkNotifySound.IsChecked = [bool]$cfg.notifications.sound_chime
                $chs = @()
                if ($cfg.notifications.windows_toast) { $chs += 'Toast' }
                if ($cfg.notifications.sound_chime) { $chs += 'Звук' }
                if ($cfg.notifications.telegram_enabled) { $chs += 'Telegram' }
                if ($cfg.notifications.ntfy_enabled) { $chs += 'ntfy' }
                $LblNotifyChannels.Text = 'Каналы: ' + $(if ($chs.Count -gt 0) { $chs -join ' + ' } else { 'Отключены' })
            }
        } finally {
            $script:IsSyncingUi = $false
        }
    }

    $script:OnQuickToggle = {
        param($sender, $e)
        if ($script:IsSyncingUi) { return }
        $item = Find-ToolByName ([string]$sender.Tag)
        if ($item) {
            $item.enabled = [bool]$sender.IsChecked
            Update-CockpitStats
            Refresh-CatalogList
        }
    }

    function Bind-QuickToggle($chk, $pattern) {
        $chk.Tag = $pattern
        $chk.Add_Click($script:OnQuickToggle)
    }

    function Refresh-ResumeBanner {
        $script:SavedSession = $null
        if ($script:BuildProcess -ne $null) { $BrdResume.Visibility = [System.Windows.Visibility]::Collapsed; return }
        $candidates = @($SessionPath)
        $tCur = if ($TxtTarget.Text) { $TxtTarget.Text.Trim() } else { '' }
        if ($tCur) {
            $candidates += (Join-Path ($tCur.TrimEnd('\')) '_Builder\session.json')
        }
        if ('__LOCAL_DIR__') {
            $candidates += (Join-Path '__LOCAL_DIR__' '_Builder\session.json')
        }
        try {
            foreach ($v in @(Get-Volume | Where-Object { $_.DriveType -eq 'Removable' -and $_.DriveLetter -and $_.Size -gt 1GB })) {
                $candidates += "$($v.DriveLetter):\_Builder\session.json"
            }
        } catch {}

        foreach ($candPath in ($candidates | Select-Object -Unique)) {
            if (-not $candPath -or -not (Test-Path $candPath)) { continue }
            try {
                $s = Get-Content $candPath -Raw -Encoding UTF8 | ConvertFrom-Json
                if (($s.status -eq 'paused' -or $s.status -eq 'running') -and $s.target) {
                    $script:SavedSession = $s
                    $resWord = if ($s.status -eq 'running') { 'Прервано' } else { 'Пауза' }
                    $LblResumeInfo.Text = "$resWord $($s.pausedAt) · Путь: $($s.target) · Выполнено: $($s.doneCount) из $($s.totalCount) ($($s.lastTool))"
                    if ($script:BuildProcess -eq $null) {
                        $script:IsSyncingUi = $true
                        try {
                            if ($s.mode -eq '4') {
                                $CmbMode.SelectedIndex = 3
                                $LblTargetTitle.Text = 'Папка для сохранения на ПК'
                            } else {
                                $CmbMode.SelectedIndex = 1
                                $LblTargetTitle.Text = 'Целевой USB-диск (буква флешки)'
                            }
                            $TxtTarget.Text = [string]$s.target
                        } finally {
                            $script:IsSyncingUi = $false
                        }
                    }
                    if ($BrdResume.Visibility -ne [System.Windows.Visibility]::Visible) {
                        $BrdResume.Visibility = [System.Windows.Visibility]::Visible
                        Invoke-PanelReveal $BrdResume -8
                    }
                    return
                }
            } catch {}
        }
        $BrdResume.Visibility = [System.Windows.Visibility]::Collapsed
    }

    function AutoDetect-Usb {
        $vols = @(Get-Volume | Where-Object { $_.DriveType -eq 'Removable' -and $_.DriveLetter -and $_.Size -gt 1GB } | Select-Object -First 1)
        if ($vols.Count -gt 0) {
            $TxtTarget.Text = "$($vols[0].DriveLetter):"
            $LblProgressTask.Text = "Найдена USB-флешка: $($vols[0].DriveLetter): ($($vols[0].FileSystemLabel))"
            return $true
        }
        return $false
    }

    $script:MaxPct = 0.0
    $script:LogProgPara = $null
    $script:LogBrushConv = New-Object System.Windows.Media.BrushConverter
    function Add-BuildLogLine($line) {
        if ([string]::IsNullOrEmpty($line)) { return }
        try {
            $isProg = ($line -match '^\s*\.\.\. ')
            $text = $line
            $color = '#CBD5E1'; $bold = $false
            if ($isProg) {
                $text = '   ↓ ' + ($line -replace '^\s*\.\.\. ', '')
                $color = '#64748B'
            }
            elseif ($line -match '^! |ОШИБКА|не скачалось') { $color = '#F87171' }
            elseif ($line -match '^\s*\[\d+/\d+\]') { $color = '#7DD3FC'; $bold = $true }
            elseif ($line -match 'уже актуально') { $color = '#5EAD84' }
            elseif ($line -match 'готово|ГОТОВО|успешно|Готово в') { $color = '#4ADE80' }
            elseif ($line -match '^=+$|^===') { $color = '#475569' }
            elseif ($line -match 'Fido|зеркал|Magnet') { $color = '#FBBF24' }

            $doc = $TxtBuildLog.Document
            $para = $null
            if ($isProg -and $script:LogProgPara -ne $null -and [object]::ReferenceEquals($doc.Blocks.LastBlock, $script:LogProgPara)) {
                $para = $script:LogProgPara
                $para.Inlines.Clear()
            } else {
                $para = New-Object System.Windows.Documents.Paragraph
                [void]$doc.Blocks.Add($para)
            }
            $run = New-Object System.Windows.Documents.Run($text)
            $run.Foreground = $script:LogBrushConv.ConvertFromString($color)
            if ($bold) { $run.FontWeight = [System.Windows.FontWeights]::Bold }
            $para.Inlines.Add($run)
            $script:LogProgPara = if ($isProg) { $para } else { $null }

            while ($doc.Blocks.Count -gt 700) { $doc.Blocks.Remove($doc.Blocks.FirstBlock) }
            $TxtBuildLog.ScrollToEnd()
        } catch {}
        if ($line -notmatch '^\s*\.\.\. ') {
            try { Add-Content -Path $BuildLogPath -Value $line -Encoding UTF8 } catch {}
        }
    }

    function Pump-BuildOutput {
        $guard = 0
        while ($script:OutTask -ne $null -and $script:OutTask.IsCompleted -and $guard -lt 300) {
            $guard++
            if ($script:OutTask.IsFaulted -or $script:OutTask.IsCanceled) { $script:OutTask = $null; break }
            $l = $script:OutTask.Result
            if ($null -eq $l) { $script:OutTask = $null; break }
            Add-BuildLogLine $l
            $script:OutTask = $script:BuildProcess.StandardOutput.ReadLineAsync()
        }
        $guard = 0
        while ($script:ErrTask -ne $null -and $script:ErrTask.IsCompleted -and $guard -lt 300) {
            $guard++
            if ($script:ErrTask.IsFaulted -or $script:ErrTask.IsCanceled) { $script:ErrTask = $null; break }
            $l = $script:ErrTask.Result
            if ($null -eq $l) { $script:ErrTask = $null; break }
            Add-BuildLogLine ('! ' + $l)
            $script:ErrTask = $script:BuildProcess.StandardError.ReadLineAsync()
        }
    }

    function Show-UsbPicker($modeVal) {
        $disks = @(Get-Disk | Where-Object { $_.BusType -eq 'USB' -and -not $_.IsSystem -and -not $_.IsBoot })
        if ($disks.Count -eq 0) {
            [System.Windows.MessageBox]::Show('USB-флешки не найдены. Вставьте флешку и повторите (или выберите режим «4 — Скачать в папку на ПК»).', 'ServiceUSB Builder PRO', 'OK', 'Warning') | Out-Null
            return $null
        }
        $dlg = New-Object System.Windows.Window
        $dlg.Title = 'Выбор USB-диска'
        if ($Window.Icon -ne $null) { $dlg.Icon = $Window.Icon }
        $dlg.Width = 540
        $dlg.SizeToContent = 'Height'
        $dlg.WindowStartupLocation = 'CenterOwner'
        $dlg.Owner = $Window
        $dlg.ResizeMode = 'NoResize'
        $dlg.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#0B1733')
        $dlg.Foreground = [System.Windows.Media.Brushes]::White
        $sp = New-Object System.Windows.Controls.StackPanel
        $sp.Margin = '16'
        $lbl = New-Object System.Windows.Controls.TextBlock
        $lbl.TextWrapping = 'Wrap'
        $lbl.Margin = '0,0,0,10'
        if ($modeVal -eq '1') {
            $lbl.Text = 'ВНИМАНИЕ: выбранный диск будет ПОЛНОСТЬЮ СТЁРТ и переразмечен под Ventoy. Все данные на нём пропадут.'
            $lbl.Foreground = [System.Windows.Media.Brushes]::OrangeRed
        } else {
            $lbl.Text = 'Выберите флешку с Ventoy: Ventoy будет обновлён без потери данных.'
        }
        $lst = New-Object System.Windows.Controls.ListBox
        $lst.Height = 150
        foreach ($d in $disks) {
            $letters = (Get-Partition -DiskNumber $d.Number -ErrorAction SilentlyContinue | Where-Object DriveLetter | ForEach-Object { "$($_.DriveLetter):" }) -join ' '
            $item = New-Object System.Windows.Controls.ListBoxItem
            $item.Content = ('[{0}]  {1}  -  {2:N1} ГБ  {3}' -f $d.Number, $d.FriendlyName, ($d.Size / 1GB), $letters)
            $item.Tag = $d.Number
            $lst.Items.Add($item) | Out-Null
        }
        $lst.SelectedIndex = 0
        $chk = New-Object System.Windows.Controls.CheckBox
        $chk.Content = 'Разметка GPT (UEFI). Без галочки - MBR, лучше для старых ПК'
        $chk.Foreground = [System.Windows.Media.Brushes]::White
        $chk.Margin = '0,10,0,0'
        if ($modeVal -ne '1') { $chk.Visibility = 'Collapsed' }
        $row = New-Object System.Windows.Controls.StackPanel
        $row.Orientation = 'Horizontal'
        $row.HorizontalAlignment = 'Right'
        $row.Margin = '0,14,0,0'
        $btnOk = New-Object System.Windows.Controls.Button
        $btnOk.Content = $(if ($modeVal -eq '1') { 'Стереть и продолжить' } else { 'Продолжить' })
        $btnOk.Padding = '14,6'
        $btnOk.Margin = '0,0,8,0'
        $btnCancel = New-Object System.Windows.Controls.Button
        $btnCancel.Content = 'Отмена'
        $btnCancel.Padding = '14,6'
        $row.Children.Add($btnOk) | Out-Null
        $row.Children.Add($btnCancel) | Out-Null
        $sp.Children.Add($lbl) | Out-Null
        $sp.Children.Add($lst) | Out-Null
        $sp.Children.Add($chk) | Out-Null
        $sp.Children.Add($row) | Out-Null
        $dlg.Content = $sp
        $res = @{ Ok = $false; Number = -1; Gpt = $false }
        $ctx = @{ Lst = $lst; Chk = $chk; Res = $res; Dlg = $dlg }
        $btnOk.Tag = $ctx
        $btnCancel.Tag = $dlg
        $btnOk.Add_Click({
            param($s, $e)
            $c = $s.Tag
            if ($c.Lst.SelectedItem) {
                $c.Res.Ok = $true
                $c.Res.Number = [int]$c.Lst.SelectedItem.Tag
                $c.Res.Gpt = [bool]$c.Chk.IsChecked
                $c.Dlg.Close()
            }
        })
        $btnCancel.Add_Click({
            param($s, $e)
            $s.Tag.Close()
        })
        $dlg.ShowDialog() | Out-Null
        if ($res.Ok) { return $res }
        return $null
    }

    function Start-BuilderProcess($modeVal, $targetVal, $isResumeRun) {
        $diskNum = -1
        $useGpt = $false
        $cleanTarget = if ($targetVal) { $targetVal.Trim() } else { '' }
        if ($modeVal -eq '4' -and $cleanTarget) {
            $cleanTarget = $cleanTarget.TrimEnd('.', '\')
            if ($cleanTarget -match '^[A-Za-z]:$') { $cleanTarget += '\' }
        }
        if (-not $isResumeRun) {
            if ($modeVal -eq '1' -or $modeVal -eq '3') {
                $pick = Show-UsbPicker $modeVal
                if (-not $pick) { $LblProgressTask.Text = 'Запуск отменён.'; return }
                $diskNum = $pick.Number
                $useGpt = $pick.Gpt
            } elseif ($modeVal -eq '2') {
                $drv = $cleanTarget.TrimEnd('.', '\', ':').ToUpper()
                if (-not $drv -or -not (Test-Path ($drv + ':\'))) {
                    $msg = "Диск '$cleanTarget' не найден. Вставьте USB-флешку с Ventoy (нажмите кнопку USB) или выберите режим «4 — Скачать в папку на ПК»."
                    $LblProgressTask.Text = $msg
                    $LblBuildError.Text = $msg
                    $BrdBuildError.Visibility = [System.Windows.Visibility]::Visible
                    Add-BuildLogLine ('! ' + $msg)
                    [System.Windows.MessageBox]::Show($msg, 'ServiceUSB Builder PRO', 'OK', 'Warning') | Out-Null
                    return
                }
            } elseif (-not $cleanTarget) {
                $LblProgressTask.Text = 'Укажите папку для сохранения.'
                return
            }
        }
        if (Test-Path $PauseFlagPath)  { Remove-Item $PauseFlagPath  -Force -ErrorAction SilentlyContinue }
        if (Test-Path $CancelFlagPath) { Remove-Item $CancelFlagPath -Force -ErrorAction SilentlyContinue }
        if (Test-Path $StatusPath)     { Remove-Item $StatusPath     -Force -ErrorAction SilentlyContinue }
        $cfg | ConvertTo-Json -Depth 6 | Set-Content $CfgPath -Encoding UTF8

        $argDrive = if ($cleanTarget) { ($cleanTarget.TrimEnd('.', '\', ':').ToUpper() + ':') } else { '' }
        $argPath = if ($cleanTarget) {
            $tp = $cleanTarget.TrimEnd('\')
            if ($tp -match '^[A-Za-z]:$') { $tp + '\.' } else { $tp }
        } else { '' }

        $callArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $ScriptPath + '"'), '-Mode', $modeVal, '-NoPrompt')
        if ($diskNum -ge 0) { $callArgs += @('-DiskNumber', [string]$diskNum) }
        if ($useGpt) { $callArgs += '-Gpt' }
        if ($modeVal -eq '2' -and $argDrive) { $callArgs += @('-TargetDrive', ('"' + $argDrive + '"')) }
        if ($modeVal -eq '4' -and $argPath)  { $callArgs += @('-TargetPath', ('"' + $argPath + '"')) }
        if ($isResumeRun) { $callArgs += '-Resume' }

        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = (Join-Path $PSHOME 'powershell.exe')
        try { if ($CurrentExePath -and ([IO.Path]::GetFileName($CurrentExePath) -ieq 'ServiceUSB-Studio.exe') -and (Test-Path $CurrentExePath)) { $psi.FileName = $CurrentExePath } } catch {}
        $psi.Arguments = ($callArgs -join ' ')
        $psi.WorkingDirectory = $Here
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.RedirectStandardInput = $true
        $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
        $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
        $psi.EnvironmentVariables['SUSB_GUI'] = '1'
        $TxtBuildLog.Document.Blocks.Clear(); $script:LogProgPara = $null
        try { Set-Content -Path $BuildLogPath -Value ("=== Старт сборки $(Get-Date -Format 'dd.MM.yyyy HH:mm:ss') ===") -Encoding UTF8 } catch {}
        try {
            $script:BuildProcess = [System.Diagnostics.Process]::Start($psi)
            $script:BuildProcess.StandardInput.Close()
        } catch {
            $script:BuildProcess = $null
            $errStart = 'Не удалось запустить сборку: ' + $_.Exception.Message
            $LblProgressTask.Text = $errStart
            $LblBuildError.Text = $errStart
            $BrdBuildError.Visibility = [System.Windows.Visibility]::Visible
            Add-BuildLogLine ('! ' + $_.Exception.Message)
            return
        }
        $script:CancelRequestedAt = $null
        $script:OutTask = $script:BuildProcess.StandardOutput.ReadLineAsync()
        $script:ErrTask = $script:BuildProcess.StandardError.ReadLineAsync()
        $BtnRun.IsEnabled = $false
        $BtnPause.IsEnabled = $true
        $BtnCancel.IsEnabled = $true
        $initPct = 2
        if ($isResumeRun -and $script:SavedSession -and [int]$script:SavedSession.totalCount -gt 0) {
            $initPct = [int][Math]::Max(2, [Math]::Min(99, [Math]::Round(([double]$script:SavedSession.doneCount / [Math]::Max(1, [double]$script:SavedSession.totalCount)) * 100)))
        }
        $script:MaxPct = [double]$initPct; Reset-Graphs; $BrdResume.Visibility = [System.Windows.Visibility]::Collapsed
        Set-ActiveNav 'build'
        $BrdBuildError.Visibility = [System.Windows.Visibility]::Collapsed
        $LblBuildError.Text = ''
        $PrgBuild.Value = $initPct
        $PrgItem.Value = 0
        $LblProgressPct.Text = "$initPct%"
        $LblItemPct.Text = '0%'
        $LblCurrentApp.Text = if ($isResumeRun) { 'Возобновление сборки с места паузы...' } else { 'Инициализация сборщика...' }
        $LblCurrentStats.Text = if ($isResumeRun) { 'Проверка уже скачанных файлов и .part/.aria2' } else { 'Подготовка списка модулей и источников' }
        $LblProgressTask.Text = 'Сборка запущена. Можно поставить на паузу или отменить в любой момент.'
        Update-StagePills 'prepare' 'running'
        Set-DownloadAnim $true
    }

    function Open-HandbookFile {
        if (Test-Path $HandbookPath) {
            Start-Process $HandbookPath
        } else {
            $LblProgressTask.Text = 'Файл «Справочник сервисника.html» не найден рядом со скриптом.'
        }
    }

    Set-ActiveNav 'overview'
    Refresh-CatalogList
    Update-CockpitStats
    Refresh-ResumeBanner
    if (-not $script:SavedSession -and ((($CmbMode.SelectedItem).Tag) -ne '4')) {
        AutoDetect-Usb | Out-Null
    }

    $NavOverview.Add_Click({ Set-ActiveNav 'overview' })
    $NavCatalog.Add_Click({ Set-ActiveNav 'catalog'; Refresh-CatalogList })
    $NavHandbook.Add_Click({ Set-ActiveNav 'handbook' })
    $NavBuild.Add_Click({ Set-ActiveNav 'build' })
    $BtnOpenBuildPage.Add_Click({ Set-ActiveNav 'build' })
    $BtnGoCatalog.Add_Click({ Set-ActiveNav 'catalog'; Refresh-CatalogList })
    $BtnHandbookCard.Add_Click({ Open-HandbookFile })
    $BtnOpenHandbook.Add_Click({ Open-HandbookFile })
    $BtnOpenHandbookFull.Add_Click({ Open-HandbookFile })

    Bind-QuickToggle $ChkWin11 'Windows 11*'
    Bind-QuickToggle $ChkWin10 'Windows 10*'
    Bind-QuickToggle $ChkStrelec '*Strelec*'
    Bind-QuickToggle $ChkHirens '*Hiren*'
    Bind-QuickToggle $ChkOffice2021 '*Office 2021*'
    Bind-QuickToggle $ChkOffice2024 '*Office 2024*'

    $CmbDriverPreset.Add_SelectionChanged({
        if ($script:IsSyncingUi) { return }
        if ($CmbDriverPreset.SelectedItem -and $cfg.driver_packs) {
            $cfg.driver_packs.preset = [string]$CmbDriverPreset.SelectedItem.Tag
            Update-CockpitStats
        }
    })

    $CmbStreams.Add_SelectionChanged({
        if ($script:IsSyncingUi) { return }
        if ($CmbStreams.SelectedItem) {
            $valStr = [int][string]$CmbStreams.SelectedItem.Tag
            if (-not $cfg.engine) { $cfg | Add-Member -NotePropertyName 'engine' -NotePropertyValue ([pscustomobject]@{ parallel_streams = $valStr }) -Force }
            else { $cfg.engine.parallel_streams = $valStr }
        }
    })

    $ChkNotifyToast.Add_Click({
        if ($script:IsSyncingUi -or -not $cfg.notifications) { return }
        $cfg.notifications.windows_toast = [bool]$ChkNotifyToast.IsChecked
        Update-CockpitStats
    })
    $ChkNotifySound.Add_Click({
        if ($script:IsSyncingUi -or -not $cfg.notifications) { return }
        $cfg.notifications.sound_chime = [bool]$ChkNotifySound.IsChecked
        Update-CockpitStats
    })

    $TxtSearch.Add_TextChanged({ Refresh-CatalogList })
    $ChkOnlyEnabled.Add_Click({ Refresh-CatalogList })
    $LstTools.AddHandler([System.Windows.Controls.Primitives.ToggleButton]::CheckedEvent, [System.Windows.RoutedEventHandler]{ Update-CockpitStats })
    $LstTools.AddHandler([System.Windows.Controls.Primitives.ToggleButton]::UncheckedEvent, [System.Windows.RoutedEventHandler]{ Update-CockpitStats })

    $CmbMode.Add_SelectionChanged({
        if ($script:IsSyncingUi) { return }
        $m = ($CmbMode.SelectedItem).Tag
        if ($m -eq '4') {
            $LblTargetTitle.Text = 'Папка для сохранения на ПК'
            if ($TxtTarget.Text -match '^[A-Z]:?$') {
                $TxtTarget.Text = '__LOCAL_DIR__'
            }
        } else {
            $LblTargetTitle.Text = 'Целевой USB-диск (буква флешки)'
            if (-not ($TxtTarget.Text -match '^[A-Z]:?$')) {
                if (-not (AutoDetect-Usb)) { $TxtTarget.Text = 'D:' }
            }
        }
    })

    $BtnRefreshDisks.Add_Click({
        if (-not (AutoDetect-Usb)) {
            $LblProgressTask.Text = 'Съёмные USB-диски не найдены. Подключите флешку или выберите режим 4.'
        }
    })

    $BtnBrowseFolder.Add_Click({
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = 'Выберите папку для сохранения файлов сборки (режим 4)'
        $dlg.ShowNewFolderButton = $true
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            $TxtTarget.Text = $dlg.SelectedPath
            $CmbMode.SelectedIndex = 3
            $LblProgressTask.Text = "Выбрана папка: $($dlg.SelectedPath)"
        }
    })

    $BtnOpenFolder.Add_Click({
        $tPath = $TxtTarget.Text.Trim()
        if ($tPath -and (Test-Path $tPath)) {
            Start-Process explorer.exe $tPath
        } else {
            Start-Process explorer.exe $Here
        }
    })

    $BtnSave.Add_Click({
        $cfg | ConvertTo-Json -Depth 6 | Set-Content $CfgPath -Encoding UTF8
        $LblProgressTask.Text = 'Конфигурация сохранена в tools.json.'
    })

    $BtnTestNotify.Add_Click({
        [System.Media.SystemSounds]::Asterisk.Play()
        $LblProgressTask.Text = 'Тестовый звуковой сигнал отправлен.'
    })

    $BtnPause.Add_Click({
        'pause' | Set-Content $PauseFlagPath -Encoding ASCII
        $BtnPause.IsEnabled = $false
        $LblCurrentStats.Text = 'Пауза запрошена — сохраняю текущий .part/.aria2 файл...'
        $LblProgressTask.Text = 'Пауза запрошена — сохраняю текущий .part файл и чекпоинт session.json...'
    })

    $BtnCancel.Add_Click({
        'cancel' | Set-Content $CancelFlagPath -Encoding ASCII
        $BtnCancel.IsEnabled = $false
        $BtnPause.IsEnabled = $false
        $script:CancelRequestedAt = [DateTime]::UtcNow
        $LblCurrentStats.Text = 'Останавливаю активную загрузку и установку...'
        $LblProgressTask.Text = 'Отмена сборки — завершаю текущий процесс...'
    })

    $BtnOpenLog.Add_Click({
        if (Test-Path $BuildLogPath) {
            Start-Process notepad.exe $BuildLogPath
        } elseif (Test-Path $GuiLogPath) {
            Start-Process notepad.exe $GuiLogPath
        } else {
            Start-Process explorer.exe $Here
        }
    })

    $BtnDiscardSession.Add_Click({
        if ($script:SavedSession -and $script:SavedSession.target) {
            $tSess = Join-Path ($script:SavedSession.target.ToString().TrimEnd('\')) '_Builder\session.json'
            if (Test-Path $tSess) { Remove-Item $tSess -Force -ErrorAction SilentlyContinue }
        }
        if (Test-Path $SessionPath) { Remove-Item $SessionPath -Force -ErrorAction SilentlyContinue }
        Refresh-ResumeBanner
        $LblProgressTask.Text = 'Сохранённый чекпоинт паузы сброшен.'
    })

    $BtnResumeSession.Add_Click({
        if ($script:SavedSession) {
            $rMode = if ($script:SavedSession.mode -eq '4') { '4' } else { '2' }
            $rTarget = [string]$script:SavedSession.target
            $script:IsSyncingUi = $true
            try {
                $CmbMode.SelectedIndex = if ($rMode -eq '4') { 3 } else { 1 }
                $TxtTarget.Text = $rTarget
            } finally { $script:IsSyncingUi = $false }
            Start-BuilderProcess $rMode $rTarget $true
        }
    })

    $BtnRun.Add_Click({
        if ($script:SavedSession -ne $null -and $script:SavedSession.status -eq 'paused') {
            $ans = [System.Windows.MessageBox]::Show(
                "Обнаружена приостановленная сборка ($($script:SavedSession.doneCount) из $($script:SavedSession.totalCount), путь: $($script:SavedSession.target)).`n`nПродолжить с места паузы?`n• Да — продолжить с места остановки (скачанные и .part/.aria2 файлы сохранятся)`n• Нет — сбросить паузу и начать заново`n• Отмена — не запускать",
                'ServiceUSB Builder PRO — Продолжение паузы',
                'YesNoCancel',
                'Question'
            )
            if ($ans -eq [System.Windows.MessageBoxResult]::Cancel) { return }
            if ($ans -eq [System.Windows.MessageBoxResult]::Yes) {
                $rMode = if ($script:SavedSession.mode -eq '4') { '4' } else { '2' }
                $rTarget = [string]$script:SavedSession.target
                $script:IsSyncingUi = $true
                try {
                    $CmbMode.SelectedIndex = if ($rMode -eq '4') { 3 } else { 1 }
                    $TxtTarget.Text = $rTarget
                } finally { $script:IsSyncingUi = $false }
                Start-BuilderProcess $rMode $rTarget $true
                return
            }
            if ($script:SavedSession.target) {
                $tSess = Join-Path ($script:SavedSession.target.ToString().TrimEnd('\')) '_Builder\session.json'
                if (Test-Path $tSess) { Remove-Item $tSess -Force -ErrorAction SilentlyContinue }
            }
            if (Test-Path $SessionPath) { Remove-Item $SessionPath -Force -ErrorAction SilentlyContinue }
            Refresh-ResumeBanner
        }
        $selectedMode = ($CmbMode.SelectedItem).Tag
        $targetVal = $TxtTarget.Text.Trim()
        Start-BuilderProcess $selectedMode $targetVal $false
    })

    function Get-GithubUpdateRepo {
        if ($cfg.updates -and $cfg.updates.github_repo) {
            return ([string]$cfg.updates.github_repo).Trim()
        }
        return $script:DefaultGithubRepo
    }

    function Test-IsNewerVersion($remoteTag, $localTag) {
        $r = ($remoteTag -replace '^[vV]', '').Trim()
        $l = ($localTag -replace '^[vV]', '').Trim()
        try {
            return ([version]$r -gt [version]$l)
        } catch {
            return ($r -ne $l -and -not [string]::IsNullOrWhiteSpace($r))
        }
    }

    $script:UpdateCheckTask = $null
    $script:UpdateWebClient = $null
    $script:UpdateCheckManual = $false

    function Check-GitHubUpdatesAsync($isManual) {
        $repo = Get-GithubUpdateRepo
        $script:UpdateCheckManual = [bool]$isManual
        if ($repo -notmatch '^[^/\s]+/[^/\s]+$') {
            if ($isManual) {
                $LblProgressTask.Text = 'Чтобы автообновление работало, укажите репозиторий (owner/repo) в настройках Экспорта или tools.json.'
            }
            return
        }

        if ($script:UpdateCheckTask -ne $null -and -not $script:UpdateCheckTask.IsCompleted) { return }

        if ($isManual) {
            $BtnCheckUpdate.IsEnabled = $false
            $LblProgressTask.Text = "Проверяю обновления в GitHub ($repo)..."
        }

        try {
            if ($script:UpdateWebClient -ne $null) { $script:UpdateWebClient.Dispose() }
            $script:UpdateWebClient = New-Object System.Net.WebClient
            $script:UpdateWebClient.Encoding = [System.Text.Encoding]::UTF8
            $script:UpdateWebClient.Headers.Add('User-Agent', 'ServiceUSB-Studio-Updater')
            $script:UpdateCheckTask = $script:UpdateWebClient.DownloadStringTaskAsync([Uri]"https://api.github.com/repos/$repo/releases/latest")
        } catch {
            $BtnCheckUpdate.IsEnabled = $true
            if ($isManual) { $LblProgressTask.Text = "Ошибка запуска проверки обновлений: $($_.Exception.Message)" }
        }
    }

    $BtnCheckUpdate.Add_Click({ Check-GitHubUpdatesAsync $true })
    $BtnDismissUpdate.Add_Click({ $BrdUpdate.Visibility = [System.Windows.Visibility]::Collapsed })
    $BtnApplyUpdate.Add_Click({
        $BtnApplyUpdate.IsEnabled = $false
        if ($script:ExeLauncherPath -and (Test-Path $script:ExeLauncherPath)) {
            $LblProgressTask.Text = 'Перезапускаю ServiceUSB-Builder-Pro.exe для автоматической установки обновления...'
            try {
                $updRoot = Join-Path $env:TEMP 'ServiceUSB-Update'
                if (-not (Test-Path $updRoot)) { New-Item -ItemType Directory $updRoot -Force | Out-Null }
                $cmdPath = Join-Path $updRoot 'relaunch-exe.cmd'
                $cmdLines = @(
                    '@echo off',
                    'timeout /t 2 /nobreak >nul',
                    ('start "" "' + $script:ExeLauncherPath + '"')
                ) -join "`r`n"
                [System.IO.File]::WriteAllText($cmdPath, $cmdLines, [System.Text.Encoding]::Default)
                Start-Process -FilePath 'cmd.exe' -ArgumentList @('/c', ('"' + $cmdPath + '"')) -WindowStyle Hidden
                $Window.Close()
                return
            } catch {
                $BtnApplyUpdate.IsEnabled = $true
                $LblProgressTask.Text = "Не удалось перезапустить лаунчер: $($_.Exception.Message)"
                return
            }
        }

        if (-not $script:PendingUpdateAssetUrl) { $BtnApplyUpdate.IsEnabled = $true; return }
        $LblProgressTask.Text = "Скачиваю обновление $($script:PendingUpdateTag) с GitHub..."
        try {
            $updRoot = Join-Path $env:TEMP 'ServiceUSB-Update'
            if (Test-Path $updRoot) { Remove-Item $updRoot -Recurse -Force -ErrorAction SilentlyContinue }
            New-Item -ItemType Directory $updRoot -Force | Out-Null
            $dlPath = Join-Path $updRoot $script:PendingUpdateAssetName

            $dlClient = New-Object System.Net.WebClient
            $dlClient.Headers.Add('User-Agent', 'ServiceUSB-Studio-Updater')
            $dlClient.DownloadFile($script:PendingUpdateAssetUrl, $dlPath)

            if ($script:PendingUpdateChecksumsUrl) {
                $sumTxt = $dlClient.DownloadString($script:PendingUpdateChecksumsUrl)
                $expectedHash = ''
                foreach ($line in ($sumTxt -split "`r?`n")) {
                    if ($line -match '^\s*([a-fA-F0-9]{64})\s+\*?(.+?)\s*$') {
                        if ($Matches[2] -eq $script:PendingUpdateAssetName) {
                            $expectedHash = $Matches[1].ToLowerInvariant()
                            break
                        }
                    }
                }
                if ($expectedHash) {
                    $actualHash = (Get-FileHash -Path $dlPath -Algorithm SHA256).Hash.ToLowerInvariant()
                    if ($actualHash -ne $expectedHash) {
                        throw "SHA-256 не совпал ($actualHash != $expectedHash)"
                    }
                }
            }

            $stageDir = Join-Path $updRoot 'stage'
            New-Item -ItemType Directory $stageDir -Force | Out-Null
            if ($dlPath -match '\.zip$') {
                Expand-Archive -Path $dlPath -DestinationPath $stageDir -Force
            } else {
                Copy-Item $dlPath (Join-Path $stageDir $script:PendingUpdateAssetName) -Force
            }

            if ($script:PendingUpdateSha) {
                [System.IO.File]::WriteAllText((Join-Path $stageDir '.version'), $script:PendingUpdateSha, (New-Object System.Text.UTF8Encoding($false)))
            }

            $exeName = if (Test-Path (Join-Path $stageDir 'ServiceUSB-Builder-Pro.exe')) { 'ServiceUSB-Builder-Pro.exe' }
                       elseif (Test-Path (Join-Path $stageDir 'ServiceUSB-Builder.exe')) { 'ServiceUSB-Builder.exe' }
                       else { '' }
            $launchCmd = if ($exeName) {
                'start "" "' + (Join-Path $Here $exeName) + '"'
            } elseif (Test-Path (Join-Path $Here 'Start-GUI.bat')) {
                'start "" "' + (Join-Path $Here 'Start-GUI.bat') + '"'
            } else {
                'start "" powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "' + (Join-Path $Here 'ServiceUSB-GUI.ps1') + '"'
            }

            $dstDir = $Here.TrimEnd('\')
            if ($dstDir -match '^[A-Za-z]:$') { $dstDir += '\.' }
            $srcDir = $stageDir.TrimEnd('\')
            $cmdPath = Join-Path $updRoot 'apply-update.cmd'
            $cmdLines = @(
                '@echo off',
                'timeout /t 2 /nobreak >nul',
                ('robocopy "' + $srcDir + '" "' + $dstDir + '" /E /XF tools.json secrets.json /R:3 /W:1 >nul'),
                $launchCmd
            ) -join "`r`n"
            [System.IO.File]::WriteAllText($cmdPath, $cmdLines, [System.Text.Encoding]::Default)

            Start-Process -FilePath 'cmd.exe' -ArgumentList @('/c', ('"' + $cmdPath + '"')) -WindowStyle Hidden
            $Window.Close()
        } catch {
            $BtnApplyUpdate.IsEnabled = $true
            $LblProgressTask.Text = "Не удалось установить обновление: $($_.Exception.Message)"
        }
    })

    $Timer = New-Object System.Windows.Threading.DispatcherTimer
    $Timer.Interval = [TimeSpan]::FromMilliseconds(600)
    # ---------- Кольцо прогресса, мини-карточка и графики ----------
    $script:NetHist = New-Object 'System.Collections.Generic.List[double]'
    $script:DiskHist = New-Object 'System.Collections.Generic.List[double]'
    $script:NetPeak = 0.0
    $script:DiskPeak = 0.0
    $script:LastNetBytes = -1
    $script:LastNetTime = $null
    $script:DiskCtr = $null
    $script:DiskCtrInst = ''
    $script:LastTarget = ''
    $script:LastStatusSpeed = 0.0

    function Update-Ring($pct) {
        try {
            $p = [Math]::Max(0.0, [Math]::Min(99.95, [double]$pct))
            if ($p -le 0.2) { $RingArc.Data = $null; return }
            $ang = $p / 100.0 * 2.0 * [Math]::PI
            $r = 69.0; $c = 75.0
            $x = $c + $r * [Math]::Sin($ang)
            $y = $c - $r * [Math]::Cos($ang)
            $large = if ($p -gt 50) { 1 } else { 0 }
            $inv = [System.Globalization.CultureInfo]::InvariantCulture
            $d = [string]::Format($inv, 'M {0},{1} A {2},{2} 0 {3} 1 {4},{5}', $c, ($c - $r), $r, $large, $x, $y)
            $RingArc.Data = [System.Windows.Media.Geometry]::Parse($d)
        } catch {}
    }

    function Sync-MiniCard {
        try {
            $LblMiniPct.Text = $LblProgressPct.Text
            $PrgMini.Value = $PrgBuild.Value
            Update-Ring $PrgBuild.Value
            if ($script:BuildProcess -ne $null -or $PrgBuild.Value -gt 0) {
                $LblMiniStatus.Text = ([string]$LblCurrentApp.Text + ' · ' + [string]$LblCurrentStats.Text)
            }
        } catch {}
    }

    function Read-SharedText($path) {
        try {
            if (-not [System.IO.File]::Exists($path)) { return '' }
            $fs = [System.IO.File]::Open($path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))
            try {
                $sr = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8)
                return $sr.ReadToEnd()
            } finally { $fs.Close() }
        } catch { return '' }
    }

    $script:NetSamples = New-Object 'System.Collections.Generic.List[object]'
    $script:NetEma = 0.0
    $script:DiskEma = 0.0
    $script:NetScale = 2.0
    $script:DiskScale = 2.0
    $script:LastWriteDrive = ''
    $script:HistMax = 120

    function Get-NetRxBytes {
        $sum = [int64]0
        try {
            foreach ($n in [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
                if ($n.OperationalStatus -eq [System.Net.NetworkInformation.OperationalStatus]::Up -and
                    $n.NetworkInterfaceType -ne [System.Net.NetworkInformation.NetworkInterfaceType]::Loopback -and
                    $n.NetworkInterfaceType -ne [System.Net.NetworkInformation.NetworkInterfaceType]::Tunnel) {
                    try { $sum += $n.GetIPv4Statistics().BytesReceived } catch {}
                }
            }
        } catch {}
        return $sum
    }

    # Скорость сети по скользящему окну ~3 с: счётчики адаптера обновляются рывками, мгновенная дельта даёт зубцы
    function Get-NetMbps {
        $now = [DateTime]::UtcNow
        $rx = Get-NetRxBytes
        [void]$script:NetSamples.Add(@($now, $rx))
        while ($script:NetSamples.Count -gt 2 -and (($now - $script:NetSamples[1][0]).TotalSeconds -gt 3.0)) { $script:NetSamples.RemoveAt(0) }
        $first = $script:NetSamples[0]
        $dt = ($now - $first[0]).TotalSeconds
        if ($dt -lt 0.5) { return 0.0 }
        return [Math]::Max(0.0, ([double]($rx - [int64]$first[1])) / 1MB / $dt)
    }

    # Счётчик диска читается в фоновом потоке: при загруженной флешке NextValue() может блокироваться на секунды
    $script:DiskShared = [hashtable]::Synchronized(@{ Drive = ''; Mb = 0.0; Ok = $false; Stop = $false })
    $script:DiskWorker = $null
    function Start-DiskWorker {
        if ($script:DiskWorker -ne $null) { return }
        try {
            $rs = [runspacefactory]::CreateRunspace()
            $rs.Open()
            $ps = [powershell]::Create()
            $ps.Runspace = $rs
            [void]$ps.AddScript({
                param($sh)
                $ctr = $null; $inst = ''
                while (-not $sh.Stop) {
                    try {
                        $d = [string]$sh.Drive
                        if ($d -match '^[A-Za-z]:') {
                            $i = $d.Substring(0, 1).ToUpper() + ':'
                            if ($i -ne $inst) {
                                if ($ctr) { try { $ctr.Dispose() } catch {} }
                                $ctr = New-Object System.Diagnostics.PerformanceCounter('LogicalDisk', 'Disk Write Bytes/sec', $i)
                                [void]$ctr.NextValue()
                                $inst = $i
                                $sh.Ok = $false
                            } else {
                                $sh.Mb = [Math]::Round($ctr.NextValue() / 1MB, 2)
                                $sh.Ok = $true
                            }
                        } else { $sh.Ok = $false }
                    } catch { $sh.Ok = $false; $inst = '' }
                    Start-Sleep -Milliseconds 1000
                }
            }).AddArgument($script:DiskShared)
            [void]$ps.BeginInvoke()
            $script:DiskWorker = $ps
        } catch { $script:DiskWorker = $null }
    }

    function Get-DiskWriteMbps {
        Start-DiskWorker
        $d = [string]$script:LastWriteDrive
        if ($d -notmatch '^[A-Za-z]:') { $d = [string]$script:LastTarget }
        $script:DiskShared.Drive = $d
        if ($script:DiskShared.Ok) { return [double]$script:DiskShared.Mb }
        return $null
    }

    function Step-Scale($cur, $vals) {
        $mx = 0.0
        foreach ($v in $vals) { if ($v -gt $mx) { $mx = $v } }
        $target = [Math]::Max(1.5, $mx * 1.18)
        if ($target -gt $cur) { return ($cur + ($target - $cur) * 0.55) }
        return ($cur + ($target - $cur) * 0.22)
    }

    function Draw-Spark($line, $fill, $canvas, $vals, $mx) {
        try {
            $w = $canvas.ActualWidth; $h = $canvas.ActualHeight
            if ($w -lt 20 -or $h -lt 20 -or $vals.Count -lt 2) { return }
            if ($mx -lt 0.5) { $mx = 0.5 }
            $n = $script:HistMax
            $step = $w / ($n - 1)
            $off = $n - $vals.Count
            $sub = 4
            $topPad = 6.0
            $botPad = 4.0
            $usableH = [Math]::Max(8.0, $h - $topPad - $botPad)
            $pts = New-Object System.Windows.Media.PointCollection
            $fpts = New-Object System.Windows.Media.PointCollection
            $fpts.Add([System.Windows.Point]::new([double]($off * $step), [double]($h - $botPad)))
            for ($i = 0; $i -lt ($vals.Count - 1); $i++) {
                $a = [double]$vals[$i]; $b = [double]$vals[$i + 1]
                for ($k = 0; $k -lt $sub; $k++) {
                    $t = $k / [double]$sub
                    $e = (1.0 - [Math]::Cos([Math]::PI * $t)) / 2.0
                    $v = $a + ($b - $a) * $e
                    $x = [double](($off + $i + $t) * $step)
                    $rawY = ($h - $botPad) - (($v / $mx) * $usableH)
                    $y = [double][Math]::Max($topPad, [Math]::Min($h - $botPad, $rawY))
                    $pt = [System.Windows.Point]::new($x, $y)
                    $pts.Add($pt); $fpts.Add($pt)
                }
            }
            $lastV = [double]$vals[$vals.Count - 1]
            $lx = [double](($n - 1) * $step)
            $rawLy = ($h - $botPad) - (($lastV / $mx) * $usableH)
            $ly = [double][Math]::Max($topPad, [Math]::Min($h - $botPad, $rawLy))
            $lpt = [System.Windows.Point]::new($lx, $ly)
            $pts.Add($lpt); $fpts.Add($lpt)
            $fpts.Add([System.Windows.Point]::new($lx, [double]($h - $botPad)))
            $line.Points = $pts
            $fill.Points = $fpts
        } catch {}
    }

    function Reset-Graphs; $BrdResume.Visibility = [System.Windows.Visibility]::Collapsed {
        $script:NetHist.Clear(); $script:DiskHist.Clear()
        $script:NetSamples.Clear()
        $script:NetPeak = 0.0; $script:DiskPeak = 0.0
        $script:NetEma = 0.0; $script:DiskEma = 0.0
        $script:NetScale = 2.0; $script:DiskScale = 2.0
        $script:LastWriteDrive = ''
        try {
            $PolyNetLine.Points = $null; $PolyNetFill.Points = $null
            $PolyDiskLine.Points = $null; $PolyDiskFill.Points = $null
            $LblNetNow.Text = '0.0 МБ/с'; $LblDiskNow.Text = '0.0 МБ/с'
            $LblNetPeak.Text = 'пик 0.0'; $LblDiskPeak.Text = 'пик 0.0'
        } catch {}
    }

    function Update-Graphs {
        try {
            $netRaw = Get-NetMbps
            $script:NetEma = if ($script:NetHist.Count -eq 0) { $netRaw } else { $script:NetEma + ($netRaw - $script:NetEma) * 0.4 }
            $netMb = [Math]::Max(0.0, $script:NetEma)

            $diskRaw = Get-DiskWriteMbps
            $viaCounter = ($diskRaw -ne $null)
            if (-not $viaCounter) { $diskRaw = [double]$script:LastStatusSpeed }
            $script:DiskEma = if ($script:DiskHist.Count -eq 0) { $diskRaw } else { $script:DiskEma + ($diskRaw - $script:DiskEma) * 0.4 }
            $diskMb = [Math]::Max(0.0, $script:DiskEma)

            $script:NetHist.Add([double]$netMb)
            $script:DiskHist.Add([double]$diskMb)
            while ($script:NetHist.Count -gt $script:HistMax) { $script:NetHist.RemoveAt(0) }
            while ($script:DiskHist.Count -gt $script:HistMax) { $script:DiskHist.RemoveAt(0) }
            if ($netRaw -gt $script:NetPeak) { $script:NetPeak = $netRaw }
            if ($diskRaw -gt $script:DiskPeak) { $script:DiskPeak = $diskRaw }

            $script:NetScale = Step-Scale $script:NetScale $script:NetHist
            $script:DiskScale = Step-Scale $script:DiskScale $script:DiskHist

            $LblNetNow.Text = ('{0:N1} МБ/с' -f $netMb)
            $LblNetPeak.Text = ('пик {0:N1} · шкала {1:N0}' -f $script:NetPeak, [Math]::Ceiling($script:NetScale))
            $LblDiskNow.Text = ('{0:N1} МБ/с' -f $diskMb)
            $LblDiskPeak.Text = ('пик {0:N1} · шкала {1:N0}' -f $script:DiskPeak, [Math]::Ceiling($script:DiskScale))
            $wd = [string]$script:LastWriteDrive
            if ($wd -notmatch '^[A-Za-z]:') { $wd = [string]$script:LastTarget }
            if ($viaCounter -and $wd -match '^[A-Za-z]:') {
                $dl = $wd.Substring(0, 1).ToUpper() + ':'
                if ($dl -eq ([string]$env:SystemDrive).ToUpper()) { $LblDiskTitle.Text = "Запись на диск $($dl) (временная папка)" }
                else { $LblDiskTitle.Text = "Запись на флешку / диск $($dl)" }
            } else { $LblDiskTitle.Text = 'Запись на диск (по ходу загрузки)' }

            Draw-Spark $PolyNetLine $PolyNetFill $CnvNet $script:NetHist $script:NetScale
            Draw-Spark $PolyDiskLine $PolyDiskFill $CnvDisk $script:DiskHist $script:DiskScale
        } catch {}
    }

    $Timer.Add_Tick({
        $ErrorActionPreference = 'Continue'
        try {
        Sync-MiniCard
        if ($script:BuildProcess -ne $null) { Update-Graphs }
        if ($script:UpdateCheckTask -ne $null -and $script:UpdateCheckTask.IsCompleted) {
            $t = $script:UpdateCheckTask
            $script:UpdateCheckTask = $null
            $BtnCheckUpdate.IsEnabled = $true
            if ($t.IsFaulted) {
                if ($script:UpdateCheckManual) {
                    $errMsg = if ($t.Exception -and $t.Exception.InnerException) { $t.Exception.InnerException.Message } else { 'ошибка сети' }
                    $LblProgressTask.Text = "Не удалось проверить GitHub: $errMsg"
                }
            } elseif (-not $t.IsCanceled) {
                try {
                    $rel = $t.Result | ConvertFrom-Json
                    $tag = ([string]$rel.tag_name).Trim()
                    $remoteSha = ([string]$rel.name).Trim()
                    $isNewer = $false
                    $remoteLabel = $tag

                    if ($tag -eq 'latest' -and $remoteSha) {
                        $shortRemote = if ($remoteSha.Length -gt 7) { $remoteSha.Substring(0, 7) } else { $remoteSha }
                        $remoteLabel = "сборка $shortRemote"
                        $isNewer = if ($script:LocalBuildSha) { ($remoteSha -ne $script:LocalBuildSha) } else { $true }
                    } else {
                        $isNewer = Test-IsNewerVersion $tag $script:LocalAppVersion
                    }

                    if (-not $isNewer) {
                        $BrdUpdate.Visibility = [System.Windows.Visibility]::Collapsed
                        if ($script:UpdateCheckManual) {
                            $LblProgressTask.Text = "Установлена актуальная версия v$($script:LocalAppVersion) ($remoteLabel)."
                        }
                    } else {
                        $assets = @($rel.assets)
                        $picked = $assets | Where-Object { $_.name -match 'Portable.*\.zip$' } | Select-Object -First 1
                        if (-not $picked) { $picked = $assets | Where-Object { $_.name -match '\.zip$' } | Select-Object -First 1 }
                        if (-not $picked) { $picked = $assets | Where-Object { $_.name -match '\.exe$' } | Select-Object -First 1 }
                        if ($picked) {
                            $sumAsset = $assets | Where-Object { $_.name -ieq 'checksums.txt' -or $_.name -ieq 'sha256sums.txt' } | Select-Object -First 1
                            $script:PendingUpdateAssetUrl = [string]$picked.browser_download_url
                            $script:PendingUpdateAssetName = [string]$picked.name
                            $script:PendingUpdateChecksumsUrl = if ($sumAsset) { [string]$sumAsset.browser_download_url } else { '' }
                            $script:PendingUpdateTag = $remoteLabel
                            $script:PendingUpdateSha = if ($remoteSha) { $remoteSha } else { $tag }
                            $LblUpdateTitle.Text = "Доступно обновление GitHub ($remoteLabel)"
                            $LblUpdateInfo.Text = "Обновление установится автоматически с сохранением вашего tools.json."
                            if ($BrdUpdate.Visibility -ne [System.Windows.Visibility]::Visible) {
                                $BrdUpdate.Visibility = [System.Windows.Visibility]::Visible
                                Invoke-PanelReveal $BrdUpdate -8
                            }
                        } elseif ($script:UpdateCheckManual) {
                            $LblProgressTask.Text = "Найдена $remoteLabel на GitHub, но в релизе ещё нет файлов обновления."
                        }
                    }
                } catch {
                    if ($script:UpdateCheckManual) { $LblProgressTask.Text = "Ошибка разбора ответа GitHub: $($_.Exception.Message)" }
                }
            }
        }

        $stText = Read-SharedText $StatusPath
        if ($stText) {
            try {
                $st = $stText | ConvertFrom-Json
                $pctNow = [double]$st.percent
                if ($pctNow -lt $script:MaxPct -and $script:BuildProcess -ne $null) { $pctNow = $script:MaxPct } else { $script:MaxPct = $pctNow }
                $PrgBuild.Value = $pctNow
                $LblProgressPct.Text = "$([int]$pctNow)%"
                if ($null -ne $st.itemPercent) {
                    $PrgItem.Value = [double]$st.itemPercent
                    $LblItemPct.Text = "$($st.itemPercent)%"
                }
                if ($st.current) {
                    $LblCurrentApp.Text = [string]$st.current
                }
                $stgCode = if ($st.stage) { [string]$st.stage } else { 'prepare' }
                $script:LastTarget = [string]$st.target
                $script:LastWriteDrive = [string]$st.writeDrive
                $script:LastStatusSpeed = if ($st.speedMbps) { [double]$st.speedMbps } else { 0.0 }
                $stState = if ($st.state) { [string]$st.state } else { 'running' }
                Update-StagePills $stgCode $stState

                $dlVal = if ($st.downloadedMb) { [double]$st.downloadedMb } else { 0 }
                $totVal = if ($st.totalMb) { [double]$st.totalMb } else { 0 }
                $spdVal = if ($st.speedMbps) { [double]$st.speedMbps } else { 0 }
                $stgTxt = if ($st.stageText) { [string]$st.stageText } else { 'Обработка' }

                $statsParts = @($stgTxt)
                if ($dlVal -gt 0 -or $totVal -gt 0) {
                    $dlStr = if ($totVal -gt 0) { "{0:N1} / {1:N1} МБ" -f $dlVal, $totVal } else { "{0:N1} МБ" -f $dlVal }
                    $statsParts += $dlStr
                }
                if ($spdVal -gt 0) {
                    $statsParts += ("{0:N1} МБ/с" -f $spdVal)
                }
                $LblCurrentStats.Text = ($statsParts -join ' · ')

                if ($st.lastError) {
                    $LblBuildError.Text = "Последняя ошибка: $($st.lastError)"
                    $BrdBuildError.Visibility = [System.Windows.Visibility]::Visible
                } elseif ($stState -eq 'completed' -or $stState -eq 'cancelled') {
                    $BrdBuildError.Visibility = [System.Windows.Visibility]::Collapsed
                }

                if ($stState -eq 'paused') {
                    Set-DownloadAnim $false
                    $LblProgressTask.Text = "На паузе ($($st.doneCount)/$($st.totalCount)) — можно выключать компьютер."
                } elseif ($stState -eq 'cancelled') {
                    Set-DownloadAnim $false
                    $LblProgressTask.Text = "Отменено пользователем ($($st.doneCount)/$($st.totalCount))."
                } elseif ($stState -eq 'error') {
                    Set-DownloadAnim $false
                    $LblProgressTask.Text = "Ошибка сборки — нажмите «Открыть лог» для подробностей."
                } elseif ($stState -eq 'completed') {
                    Set-DownloadAnim $false
                    $LblProgressTask.Text = "Сборка полностью завершена ($($st.doneCount)/$($st.totalCount))!"
                } else {
                    Set-DownloadAnim $true
                    $LblProgressTask.Text = "Модуль $($st.doneCount)/$($st.totalCount) · обновлено $($st.updatedAt)"
                }
            } catch {}
        }

        if ($script:BuildProcess -ne $null) {
            Pump-BuildOutput
            if (-not $script:BuildProcess.HasExited -and $script:CancelRequestedAt -ne $null) {
                if (([DateTime]::UtcNow - $script:CancelRequestedAt).TotalSeconds -ge 2.2) {
                    try { & taskkill.exe /PID $script:BuildProcess.Id /T /F *> $null } catch {}
                    $script:CancelRequestedAt = $null
                    Add-BuildLogLine '! Сборка принудительно остановлена пользователем.'
                    $LblCurrentApp.Text = 'Сборка отменена'
                    $LblCurrentStats.Text = 'Операция остановлена пользователем'
                    Update-StagePills 'prepare' 'cancelled'
                    Set-DownloadAnim $false
                }
            }
            if ($script:BuildProcess.HasExited) {
                for ($k = 0; $k -lt 40 -and ($script:OutTask -ne $null -or $script:ErrTask -ne $null); $k++) {
                    if ($script:OutTask -ne $null) { try { [void]$script:OutTask.Wait(100) } catch {} }
                    if ($script:ErrTask -ne $null) { try { [void]$script:ErrTask.Wait(100) } catch {} }
                    Pump-BuildOutput
                }
                $exitCode = $script:BuildProcess.ExitCode
                Set-DownloadAnim $false
                if ($script:CancelRequestedAt -ne $null) {
                    Update-StagePills 'prepare' 'cancelled'
                    $LblCurrentApp.Text = 'Сборка отменена'
                    $LblCurrentStats.Text = 'Операция остановлена пользователем'
                    $LblProgressTask.Text = 'Сборка отменена.'
                } elseif ($exitCode -ne 0 -and $exitCode -ne $null) {
                    Update-StagePills 'download' 'error'
                    $LblProgressTask.Text = "Сборка завершилась с ошибкой (код $exitCode). Нажмите «Открыть лог»."
                    if (-not $LblBuildError.Text) {
                        $LblBuildError.Text = "Процесс завершился с кодом $exitCode — подробности в build.log (кнопка «Открыть лог»)."
                        $BrdBuildError.Visibility = [System.Windows.Visibility]::Visible
                    }
                }
                $script:BuildProcess = $null
                $script:OutTask = $null
                $script:ErrTask = $null
                $script:CancelRequestedAt = $null
                $BtnRun.IsEnabled = $true
                $BtnPause.IsEnabled = $false
                $BtnCancel.IsEnabled = $false
                Refresh-ResumeBanner
            }
        }
        } catch {
            try { Add-Content -Path $GuiLogPath -Value ("[tick] " + $_.Exception.Message) -Encoding UTF8 } catch {}
        }
    })
    $CnvNet.Add_SizeChanged({ Draw-Spark $PolyNetLine $PolyNetFill $CnvNet $script:NetHist $script:NetScale })
    $CnvDisk.Add_SizeChanged({ Draw-Spark $PolyDiskLine $PolyDiskFill $CnvDisk $script:DiskHist $script:DiskScale })
    $Timer.Start()

    $autoChk = if ($cfg.updates -and $null -ne $cfg.updates.auto_check) { [bool]$cfg.updates.auto_check } else { $true }
    if ($autoChk) {
        Check-GitHubUpdatesAsync $false
    }

    $Window.Add_Closed({ try { $script:DiskShared.Stop = $true } catch {} })
    $Window.Add_Closing({
        param($s, $e)
        if ($script:BuildProcess -ne $null -and -not $script:BuildProcess.HasExited) {
            $r = [System.Windows.MessageBox]::Show('Сборка ещё идёт. Остановить её и закрыть программу?', 'ServiceUSB Builder PRO', 'YesNo', 'Question')
            if ($r -ne 'Yes') { $e.Cancel = $true; return }
            try { & taskkill.exe /PID $script:BuildProcess.Id /T /F | Out-Null } catch {}
        }
    })

    $Window.ShowDialog() | Out-Null
    $Timer.Stop()
} catch {
    $errText = $_.Exception.ToString()
    try {
        [System.Windows.MessageBox]::Show("Ошибка запуска ServiceUSB Builder PRO:`n`n$errText", 'ServiceUSB Builder PRO', 'OK', 'Error') | Out-Null
    } catch {
        Write-Host ""
        Write-Host "[ОШИБКА ЗАПУСКА GUI]" -ForegroundColor Red
        Write-Host $errText -ForegroundColor Yellow
        Read-Host "Нажмите Enter для выхода"
    }
    exit 1
}
