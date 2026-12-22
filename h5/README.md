# 活成这样子 · H5 切片

当前版本是可独立运行的浏览器试玩原型，覆盖开始页、角色创建、首月事件回应、月度结算、继续到下一月和本机浏览器存档。它暂时使用独立的切片模拟规则，尚未连接原 UrhoX Lua 模拟系统。

## 本地开发

需要 Node.js 20.19+ 或 22.12+。

```sh
npm install
npm run dev
```

## 生产构建

```sh
npm run build
npm run preview
```

构建产物在 `dist/`。itch.io 上传时，将 `dist/` 内所有文件压缩为 zip；`index.html` 必须位于 zip 根目录。`vite.config.ts` 使用相对资源路径，支持嵌套托管路径。

存档保存在浏览器 `localStorage`，清理浏览数据会删除存档；不同浏览器或设备之间不会自动同步。页面素材直接从项目根目录 `assets/` 提供。
