Describe "Download-DebPackage" {
    BeforeEach {
        Import-Module -Name (Join-Path -Path $PSScriptRoot -ChildPath '..', 'src', 'DebGet.psd1') -Force
        if (Test-Path 'TestDrive:\out') {
            Remove-Item -Path 'TestDrive:\out' -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    It "Downloads a single package" {
        # パッケージをダウンロードするリポジトリを設定する
        Set-DebRepository -Repository @(
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://archive.ubuntu.com/ubuntu/'
                Suite        = 'jammy'
                Component    = 'main'
                Architecture = 'amd64'
            }
        )

        # 設定されたリポジトリからパッケージ一覧を取得する
        Update-DebRepository

        $outputDirectory = New-Item -Path (Join-Path -Path 'TestDrive:' -ChildPath 'out') -ItemType Directory
        # 依存解決せずに指定されたパッケージをダウンロード
        Download-DebPackage -Name 'libc6' -OutputDirectory $outputDirectory.FullName -NoDependency

        ($outputDirectory | Get-ChildItem -File).Length | Should -Be 1
        ($outputDirectory | Get-ChildItem -File).Name | Should -Match '^libc6_.*_amd64\.deb$'
    }

    It "Downloads package with dependency" {
        # パッケージをダウンロードするリポジトリを設定する
        Set-DebRepository -Repository @(
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://archive.ubuntu.com/ubuntu/'
                Suite        = 'jammy'
                Component    = 'main'
                Architecture = 'amd64'
            }
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://archive.ubuntu.com/ubuntu/'
                Suite        = 'jammy-updates'
                Component    = 'main'
                Architecture = 'amd64'
            }
        )

        # 設定されたリポジトリからパッケージ一覧を取得する
        Update-DebRepository

        $outputDirectory = New-Item -Path (Join-Path -Path 'TestDrive:' -ChildPath 'out') -ItemType Directory
        # 指定されたパッケージに加えて依存するパッケージも同時にダウンロード
        Download-DebPackage -Name 'libc6' -OutputDirectory $outputDirectory.FullName

        ($outputDirectory | Get-ChildItem -File).Length | Should -Be 3
        ($outputDirectory | Get-ChildItem -File | Sort-Object Name)[0] | Should -Match '^gcc-12-base_.*_amd64\.deb$'
        ($outputDirectory | Get-ChildItem -File | Sort-Object Name)[1] | Should -Match '^libc6_.*_amd64\.deb$'
        ($outputDirectory | Get-ChildItem -File | Sort-Object Name)[2] | Should -Match '^libgcc-s1_.*_amd64\.deb$'
    }

    It "Downloads multiple packages without dependendy" {
        # パッケージをダウンロードするリポジトリを設定する
        Set-DebRepository -Repository @(
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://archive.ubuntu.com/ubuntu/'
                Suite        = 'jammy'
                Component    = 'main'
                Architecture = 'amd64'
            }
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://archive.ubuntu.com/ubuntu/'
                Suite        = 'jammy-updates'
                Component    = 'main'
                Architecture = 'amd64'
            }
        )

        # 設定されたリポジトリからパッケージ一覧を取得する
        Update-DebRepository

        $outputDirectory = New-Item -Path (Join-Path -Path 'TestDrive:' -ChildPath 'out') -ItemType Directory
        # 複数のパッケージを指定してダウンロード
        Download-DebPackage -Name 'libc6', 'libaom-dev' -OutputDirectory $outputDirectory.FullName -NoDependency

        ($outputDirectory | Get-ChildItem -File).Length | Should -Be 2
        ($outputDirectory | Get-ChildItem -File | Sort-Object Name)[0] | Should -Match '^libaom-dev_.*_amd64\.deb$'
        ($outputDirectory | Get-ChildItem -File | Sort-Object Name)[1] | Should -Match '^libc6_.*_amd64\.deb$'
    }

    It "Downloads multiple packages with dependency" {
        # パッケージをダウンロードするリポジトリを設定する
        Set-DebRepository -Repository @(
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://archive.ubuntu.com/ubuntu/'
                Suite        = 'jammy'
                Component    = 'main'
                Architecture = 'amd64'
            }
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://archive.ubuntu.com/ubuntu/'
                Suite        = 'jammy-updates'
                Component    = 'main'
                Architecture = 'amd64'
            }
        )

        # 設定されたリポジトリからパッケージ一覧を取得する
        Update-DebRepository

        $outputDirectory = New-Item -Path (Join-Path -Path 'TestDrive:' -ChildPath 'out') -ItemType Directory
        # 複数のパッケージを指定して依存パッケージも含めてダウンロード
        Download-DebPackage -Name 'libc6', 'libaom-dev' -OutputDirectory $outputDirectory.FullName

        ($outputDirectory | Get-ChildItem -File).Length | Should -Be 5
        ($outputDirectory | Get-ChildItem -File | Sort-Object Name)[0] | Should -Match '^libaom3_.*_amd64\.deb$'
        ($outputDirectory | Get-ChildItem -File | Sort-Object Name)[1] | Should -Match '^libaom-dev_.*_amd64\.deb$'
        ($outputDirectory | Get-ChildItem -File | Sort-Object Name)[2] | Should -Match '^libc6_.*_amd64\.deb$'
        ($outputDirectory | Get-ChildItem -File | Sort-Object Name)[3] | Should -Match '^libgcc-s1_.*_amd64\.deb$'
        ($outputDirectory | Get-ChildItem -File | Sort-Object Name)[4] | Should -Match '^gcc-12-base_.*_amd64\.deb$'
    }

    It "Failed to download if package not found in repositories set" {
        # パッケージをダウンロードするリポジトリを設定する
        Set-DebRepository -Repository @(
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://archive.ubuntu.com/ubuntu/'
                Suite        = 'jammy'
                Component    = 'main'
                Architecture = 'amd64'
            }
        )

        # 設定されたリポジトリからパッケージ一覧を取得する
        Update-DebRepository

        $outputDirectory = New-Item -Path (Join-Path -Path 'TestDrive:' -ChildPath 'out') -ItemType Directory
        # 設定したリポジトリに存在しないパッケージをダウンロード
        { Download-DebPackage -Name 'libgcc-s1' -OutputDirectory $outputDirectory.FullName -NoDependency } | Should -Throw "Failed to download. Package not found: libgcc-s1"
    }

    It "Failed to download if dependency package not found in repositories set" {
        # パッケージをダウンロードするリポジトリを設定する
        Set-DebRepository -Repository @(
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://archive.ubuntu.com/ubuntu/'
                Suite        = 'jammy'
                Component    = 'main'
                Architecture = 'amd64'
            }
        )

        # 設定されたリポジトリからパッケージ一覧を取得する
        Update-DebRepository

        $outputDirectory = New-Item -Path (Join-Path -Path 'TestDrive:' -ChildPath 'out') -ItemType Directory
        # 設定したリポジトリに存在しない依存パッケージを含むパッケージをダウンロード
        { Download-DebPackage -Name 'libc6' -OutputDirectory $outputDirectory.FullName } | Should -Throw "Failed to download. Dependency packages not found: libgcc-s1"
    }

    It "Failed to download if repository not set" {
        $outputDirectory = New-Item -Path (Join-Path -Path 'TestDrive:' -ChildPath 'out') -ItemType Directory
        # リポジトリが設定されていない状態でパッケージをダウンロード
        { Download-DebPackage -Name 'libc6' -OutputDirectory $outputDirectory.FullName } | Should -Throw "Failed to download. Repository not set"
    }

    It "Failed to download if package list not updated" {
        # パッケージをダウンロードするリポジトリを設定する
        Set-DebRepository -Repository @(
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://archive.ubuntu.com/ubuntu/'
                Suite        = 'jammy'
                Component    = 'main'
                Architecture = 'amd64'
            }
        )

        $outputDirectory = New-Item -Path (Join-Path -Path 'TestDrive:' -ChildPath 'out') -ItemType Directory
        # パッケージ一覧を更新せずにパッケージをダウンロード
        { Download-DebPackage -Name 'libc6' -OutputDirectory $outputDirectory.FullName -NoDependency } | Should -Throw "Failed to download. Package list not updated"
    }
}