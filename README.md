# Alma 子智能体同步

这个公开仓库保存来源电脑的 Alma 子智能体配置。`alma-agent-profiles.json` 包含角色 ID、提示词、委派关系、执行模式、偏好模型和推理档位。各台电脑单独管理中继、证书、代理和模型账号。

## 在 win-dev 导入

保持 Alma 运行，在 PowerShell 执行以下命令。克隆公开仓库无需登录 GitHub。

```powershell
git clone https://github.com/airpot/alma-agent-sync.git
Set-Location alma-agent-sync
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Sync-AlmaAgents.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Sync-AlmaAgents.ps1 -Mode Apply
```

第一条脚本命令预览差异。第二条按角色 ID 更新已有角色、添加缺少的角色，并保留目标机独有的角色。写入前会在仓库目录生成本地备份，写入后会读回验证。脚本使用运行中的 Alma 在本机提供的默认 API 端口 `23001`。若 Alma 依然显示旧角色，关闭后重新打开设置页。请确认目标机已配置相应的 `magpie:auto/` 模型。

## 后续同步

在来源电脑更新角色后，在本仓库目录重新导出，检查提示词内容后提交并推送：

```powershell
$agents = (Invoke-RestMethod 'http://localhost:23001/api/settings').agents
ConvertTo-Json -InputObject @($agents.profiles) -Depth 50 |
    Set-Content -LiteralPath .\alma-agent-profiles.json -Encoding UTF8
```

目标电脑执行 `git pull --ff-only`，再按前面的步骤预览和应用。提交前检查提示词里的凭据、内部地址和机器专用路径。
