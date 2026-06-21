Describe "Update-DebRepository" {
    BeforeEach {
        Import-Module -Name (Join-Path -Path $PSScriptRoot -ChildPath '..', 'src', 'DebGet.psd1') -Force
    }

    It "Failed to update package if repository not set" {
        { Update-DebRepository } | Should -Throw "Failed to update packages. Repository not set."
    }

    It "Succeeds with a repository that provides only Packages.xz (deb.debian.org bookworm-updates main)" {
        # Packages.xz しか存在しないリポジトリを設定する
        Set-DebRepository -Repository @(
            [PSCustomObject]@{
                Type         = 'deb'
                Uri          = 'http://deb.debian.org/debian'
                Suite        = 'bookworm-updates'
                Component    = 'main'
                Architecture = 'amd64'
            }
        )

        # エラーが発生しないことを確認する
        { Update-DebRepository } | Should -Not -Throw
    }
}