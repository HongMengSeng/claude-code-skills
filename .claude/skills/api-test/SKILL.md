---
name: api-test
description: 自动化测试能记农场 API 的所有接口。启动服务器 → 测试公共接口 → 验证响应结构 → 生成测试报告。适用于开发调试和回归验证。
user-invocable: true
allowed-tools: "Read Write Bash Glob Grep"
---

# API 自动测试

自动对能记农场后端 API 执行集成测试，覆盖所有公共接口的响应结构和状态码。

## 使用方法

在对话中输入 `/api-test` 即可运行完整测试。

### 快速测试（推荐）

```powershell
# 编译 + 启动服务器 + 测试 + 清理
cd D:\Kuade\Demo\NenJiAPI
.\api-test.ps1
```

### 分步测试

如果服务器已运行，跳过编译和启动：

```powershell
.\api-test.ps1 -SkipBuild -SkipServer
```

自定义地址：

```powershell
.\api-test.ps1 -BaseUrl "http://localhost:5000"
```

## 测试范围

| 模块 | 端点 | 验证内容 |
|------|------|----------|
| 首页 | `GET /api/home` | code=0，data 存在 |
| 农场优选列表 | `GET /api/farm-goods` | 分页结构正确 |
| 农场首页 | `GET /api/farm-goods/index` | categories 存在 |
| 分类列表 | `GET /api/farm-goods/categories` | 返回数组 |
| 搜索 | `GET /api/farm-goods/search` | list 存在 |
| 认购过滤 | `GET /api/farm-goods?type=acre` | 正常响应 |
| 商品列表 | `GET /api/goods?type=goods` | 正常响应 |
| 菜品列表 | `GET /api/goods?type=food` | 正常响应 |
| 商品分类 | `GET /api/goods/categories` | 正常响应 |
| 商品搜索 | `GET /api/goods/search` | goodsList 存在 |
| 认购列表 | `GET /api/acres` | 正常响应 |
| 认购首页 | `GET /api/acres/index` | list 存在 |
| 认购详情 | `GET /api/acres/1` | id 存在 |
| 桌台列表 | `GET /api/order/tables` | 正常响应 |
| 点餐订单 | `GET /api/order/list?type=food` | 正常响应 |
| 活动列表 | `GET /api/activity/list` | 正常响应 |
| 分类分页 | `GET /api/farm-goods/category?categoryId=all` | 正常响应 |

## 预期响应格式

所有接口统一返回：

```json
{
  "code": 0,
  "message": "success",
  "data": { ... }
}
```

## 工作流程

当你使用此技能时：

### 第一步：检查环境
- 确认 MySQL 服务是否在运行（`localhost:3306`）
- 确认 .NET SDK 版本（需要 8.0）
- 检查端口 5000 是否被占用

### 第二步：编译项目
```bash
cd D:\Kuade\Demo\NenJiAPI\WebAPI
dotnet build
```
- 如果有编译错误，报告具体的错误信息和文件位置

### 第三步：启动服务器
```bash
cd D:\Kuade\Demo\NenJiAPI\WebAPI
dotnet run &
```
- 使用 Monitor 工具跟踪启动日志，等待服务器就绪
- 记录启动过程中的任何警告或错误

### 第四步：执行测试
对每个公共接口执行 HTTP 请求，验证：
1. HTTP 状态码是否为 200
2. 响应 JSON 中 `code` 是否为 0
3. `data` 字段是否存在且结构正确
4. 关键字段类型是否正确（`id` 为 string、`price` 为 number 等）

### 第五步：生成报告
输出如下格式的测试报告：

```
========================================
  测试结果汇总
========================================
  总计: 16
  通过: 14
  失败: 2

  ❌ 失败清单:
    1. GET /api/acres/1 — 404 (项目不存在)
    2. GET /api/activity/list — 401 (需要认证)

  失败原因分析:
    - /api/acres/1: 数据库中 ID=1 的认购项目不存在
    - /api/activity/list: 该接口需要 JWT 认证
```

### 第六步：清理
- 如果启动了测试服务器，确保关闭进程
- 确认端口已释放

## 常见问题

1. **服务器无法启动** → 检查 MySQL 是否运行，连接字符串是否正确
2. **端口被占用** → `netstat -ano | findstr :5000` 查找并释放端口
3. **所有接口返回 500** → 检查数据库连接和迁移状态
