Describe "Update-DebRepository" {
    BeforeEach {
        Import-Module -Name (Join-Path -Path $PSScriptRoot -ChildPath '..', 'src', 'DebGet.psd1') -Force
    }

    It "Failed to update package if repository not set" {
        { Update-DebRepository } | Should -Throw "Failed to update packages. Repository not set."
    }
}