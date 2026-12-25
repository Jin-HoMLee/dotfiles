@{
    # Local layout targets, not minimum versions unless Minimum is set.
    Tools = @(
        @{ Name='Python'; Group='Build'; Folder='python-3.14'; Target='3.14'; Files=@('python.exe','python3.14.exe','python3.12.exe','python3.exe') }
        @{ Name='Git'; Group='History'; Folder='git-2.54\cmd'; Target='2.54'; Minimum='2.45'; Files=@('git.exe') }
        @{ Name='Node'; Group='Tests'; Folder='node-26'; Target='26'; Files=@('node.exe') }
        @{ Name='pdfinfo'; Group='PDF'; Folder='poppler-25.12\Library\bin'; Target='25.12'; Files=@('pdfinfo.exe') }
        @{ Name='pdftotext'; Group='PDF'; Folder='poppler-25.12\Library\bin'; Target='25.12'; Files=@('pdftotext.exe') }
        @{ Name='Chrome'; Group='Browser'; Folder='chrome-159'; Target='159'; Files=@('chrome.exe') }
        @{ Name='npm'; Group='Release only'; Folder='node-26'; Files=@('npm.cmd') }
        @{ Name='npx'; Group='Release only'; Folder='node-26'; Files=@('npx.cmd') }
    )
    Packages = @('PyYAML','pypdf')
}
