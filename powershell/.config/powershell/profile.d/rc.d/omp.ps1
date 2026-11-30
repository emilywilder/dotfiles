if (Get-Command -CommandType Application -Name oh-my-posh -ErrorAction SilentlyContinue) {
    $config = Join-Path $env:XDG_CONFIG_HOME omp catppuccin_frappe.omp.json
    oh-my-posh init pwsh --config "$config" | Invoke-Expression
    Remove-Variable config
}
