Describe "Save-DebPackage" {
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
                Suite        = 'jammy-updates'
                Component    = 'restricted'
                Architecture = 'amd64'
            }
        )

        # 設定されたリポジトリからパッケージ一覧を取得する
        Update-DebRepository

        $outputDirectory = New-Item -Path (Join-Path -Path 'TestDrive:' -ChildPath 'out') -ItemType Directory
        # 依存解決せずに指定されたパッケージをダウンロード
        Save-DebPackage -Name 'libnvidia-cfg1-390' -OutputDirectory $outputDirectory.FullName -NoDependency

        @($outputDirectory | Get-ChildItem -File).Length | Should -Be 1
        @($outputDirectory | Get-ChildItem -File)[0].Name | Should -Match '^libnvidia-cfg1-390_.*_(?:amd64|all)\.deb$'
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
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://archive.ubuntu.com/ubuntu/'
                Suite        = 'jammy-updates'
                Component    = 'restricted'
                Architecture = 'amd64'
            }
        )

        # 設定されたリポジトリからパッケージ一覧を取得する
        Update-DebRepository

        $outputDirectory = New-Item -Path (Join-Path -Path 'TestDrive:' -ChildPath 'out') -ItemType Directory
        # 指定されたパッケージに加えて依存するパッケージも同時にダウンロード
        Save-DebPackage -Name 'libnvidia-cfg1-390' -OutputDirectory $outputDirectory.FullName

        @($outputDirectory | Get-ChildItem -File).Length | Should -Be 5
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[0].Name | Should -Match '^gcc-12-base_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[1].Name | Should -Match '^libc6_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[2].Name | Should -Match '^libcrypt1_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[3].Name | Should -Match '^libgcc-s1_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[4].Name | Should -Match '^libnvidia-cfg1-390_.*_(?:amd64|all)\.deb$'
    }

    It "Downloads multiple packages without dependendy" {
        # パッケージをダウンロードするリポジトリを設定する
        Set-DebRepository -Repository @(
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://archive.ubuntu.com/ubuntu/'
                Suite        = 'jammy-updates'
                Component    = 'main'
                Architecture = 'amd64'
            }
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://archive.ubuntu.com/ubuntu/'
                Suite        = 'jammy-updates'
                Component    = 'restricted'
                Architecture = 'amd64'
            }
        )

        # 設定されたリポジトリからパッケージ一覧を取得する
        Update-DebRepository

        $outputDirectory = New-Item -Path (Join-Path -Path 'TestDrive:' -ChildPath 'out') -ItemType Directory
        # 複数のパッケージを指定してダウンロード
        Save-DebPackage -Name 'libnvidia-cfg1-390', 'advancecomp' -OutputDirectory $outputDirectory.FullName -NoDependency

        @($outputDirectory | Get-ChildItem -File).Length | Should -Be 2
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[0].Name | Should -Match '^advancecomp_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[1].Name | Should -Match '^libnvidia-cfg1-390_.*_(?:amd64|all)\.deb$'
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
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://archive.ubuntu.com/ubuntu/'
                Suite        = 'jammy-updates'
                Component    = 'restricted'
                Architecture = 'amd64'
            }
        )

        # 設定されたリポジトリからパッケージ一覧を取得する
        Update-DebRepository

        $outputDirectory = New-Item -Path (Join-Path -Path 'TestDrive:' -ChildPath 'out') -ItemType Directory
        # 複数のパッケージを指定して依存パッケージも含めてダウンロード
        Save-DebPackage -Name 'libnvidia-cfg1-390', 'advancecomp' -OutputDirectory $outputDirectory.FullName

        @($outputDirectory | Get-ChildItem -File).Length | Should -Be 8
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[0].Name | Should -Match '^advancecomp_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[1].Name | Should -Match '^gcc-12-base_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[2].Name | Should -Match '^libc6_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[3].Name | Should -Match '^libcrypt1_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[4].Name | Should -Match '^libgcc-s1_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[5].Name | Should -Match '^libnvidia-cfg1-390_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[6].Name | Should -Match '^libstdc\+\+6_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[7].Name | Should -Match '^zlib1g_.*_(?:amd64|all)\.deb$'
    }

    It "Failed to download if package not found in repositories set" {
        # パッケージをダウンロードするリポジトリを設定する
        Set-DebRepository -Repository @(
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://archive.ubuntu.com/ubuntu/'
                Suite        = 'jammy-updates'
                Component    = 'restricted'
                Architecture = 'amd64'
            }
        )

        # 設定されたリポジトリからパッケージ一覧を取得する
        Update-DebRepository

        $outputDirectory = New-Item -Path (Join-Path -Path 'TestDrive:' -ChildPath 'out') -ItemType Directory
        # 設定したリポジトリに存在しないパッケージをダウンロード
        { Save-DebPackage -Name 'advancecomp' -OutputDirectory $outputDirectory.FullName -NoDependency } | Should -Throw "Failed to download. Package not found: advancecomp"
    }

    It "Failed to download if dependency package not found in repositories set" {
        # パッケージをダウンロードするリポジトリを設定する
        Set-DebRepository -Repository @(
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://archive.ubuntu.com/ubuntu/'
                Suite        = 'jammy-updates'
                Component    = 'restricted'
                Architecture = 'amd64'
            }
        )

        # 設定されたリポジトリからパッケージ一覧を取得する
        Update-DebRepository

        $outputDirectory = New-Item -Path (Join-Path -Path 'TestDrive:' -ChildPath 'out') -ItemType Directory
        # 設定したリポジトリに存在しない依存パッケージを含むパッケージをダウンロード
        { Save-DebPackage -Name 'libnvidia-compute-535' -OutputDirectory $outputDirectory.FullName } | Should -Throw "Failed to download. Dependency packages not found: libc6, libgcc-s1, libssl3"
    }

    It "Failed to download if repository not set" {
        $outputDirectory = New-Item -Path (Join-Path -Path 'TestDrive:' -ChildPath 'out') -ItemType Directory
        # リポジトリが設定されていない状態でパッケージをダウンロード
        { Save-DebPackage -Name 'libc6' -OutputDirectory $outputDirectory.FullName } | Should -Throw "Failed to download. Repository not set"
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
        { Save-DebPackage -Name 'libc6' -OutputDirectory $outputDirectory.FullName -NoDependency } | Should -Throw "Failed to download. Package list not updated"
    }

    It "Downloads packages with dependency like packagename:any" {
        # パッケージをダウンロードするリポジトリを設定する
        Set-DebRepository -Repository @(
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://deb.debian.org/debian/'
                Suite        = 'bookworm'
                Component    = 'main'
                Architecture = 'amd64'
            }
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://deb.debian.org/debian/'
                Suite        = 'bookworm-updates'
                Component    = 'main'
                Architecture = 'amd64'
            }
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://deb.debian.org/debian-security/'
                Suite        = 'bookworm-security'
                Component    = 'main'
                Architecture = 'amd64'
            }
        )

        # 設定されたリポジトリからパッケージ一覧を取得する
        Update-DebRepository

        $outputDirectory = New-Item -Path (Join-Path -Path 'TestDrive:' -ChildPath 'out') -ItemType Directory
        # 指定されたパッケージに加えて依存するパッケージも同時にダウンロード
        Save-DebPackage -Name 'colortest' -OutputDirectory $outputDirectory.FullName

        @($outputDirectory | Get-ChildItem -File).Length | Should -Be 17
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[0].Name | Should -Match '^base-files_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[1].Name | Should -Match '^bash_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[2].Name | Should -Match '^colortest_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[3].Name | Should -Match '^debianutils_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[4].Name | Should -Match '^gcc-12-base_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[5].Name | Should -Match '^libbz2-1\.0_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[6].Name | Should -Match '^libc6_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[7].Name | Should -Match '^libcrypt1_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[8].Name | Should -Match '^libdb5\.3_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[9].Name | Should -Match '^libgcc-s1_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[10].Name | Should -Match '^libgdbm-compat4_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[11].Name | Should -Match '^libgdbm6_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[12].Name | Should -Match '^libperl5\.36_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[13].Name | Should -Match '^perl_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[14].Name | Should -Match '^perl-base_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[15].Name | Should -Match '^perl-modules-5\.36_.*_(?:amd64|all)\.deb$'
        @($outputDirectory | Get-ChildItem -File | Sort-Object Name)[16].Name | Should -Match '^zlib1g_.*_(?:amd64|all)\.deb$'
    }
}