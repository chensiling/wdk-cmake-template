# Windows 驱动项目模板

基于 CMake 的 Windows 内核驱动（x64）最小构建模板。

## 环境要求

- **Visual Studio 2022**（含 MSVC C/C++ 工具链）
- **Windows Driver Kit (WDK)**（随 VS 安装或独立安装）
- **CMake 3.20+**

建议在 **Developer Command Prompt** 中运行（脚本会自动通过 `vswhere` 检测工具链）。

## 快速开始

```cmd
build_driver.bat
```

执行流程：
1. 从 `build_config/CMakeLists.txt.template` 生成 `CMakeLists.txt`
2. CMake 配置（VS 生成器，x64）
3. 编译 **Debug** 和 **Release** 两个版本
4. 对 `driver_files/` 中的 INF 文件执行 `stampinf.exe`
5. 自动 strip，仅保留 `.sys` 和 `.pdb`

## 目录结构

```
.
├── src/                            # 驱动源码（.c, .cpp, .h 等）
├── driver_files/                   # 可选 INF 文件
├── build_config/
│   ├── CMakeLists.txt.template     # CMake 构建模板
│   └── build_options.cmake         # 项目级构建选项（额外库、编译参数等）
├── build_driver.bat                # 一键构建脚本
├── setup_vscode.bat                # 生成 VS Code IntelliSense 配置
└── build/                          # 构建产物（自动生成）
    ├── Debug/
    │   ├── 项目名.sys
    │   └── 项目名.pdb
    └── Release/
        ├── 项目名.sys
        └── 项目名.pdb
```

## 构建命令

| 命令 | 说明 |
|------|------|
| `build_driver.bat` | 完整构建：配置 → 编译（Debug + Release）→ strip |
| `build_driver.bat clean` | 删除 `build/` 和 `CMakeLists.txt` |
| `build_driver.bat strip` | 清理中间产物，仅保留 `.sys` 和 `.pdb` |

## 自定义配置

### 通过 `build_options.cmake`

```cmake
set(DRIVER_ENTRY_POINT DriverEntry)
set(DRIVER_OPTIMIZATION /Od)
set(DRIVER_WARNING_LEVEL 4)
set(DRIVER_WARNINGS_AS_ERRORS ON)
set(DRIVER_DISABLED_WARNINGS 4201 4324)
list(APPEND DRIVER_EXTRA_LIBS fltMgr.lib)
list(APPEND DRIVER_EXTRA_INCLUDE_DIRS "${CMAKE_CURRENT_SOURCE_DIR}/include")
list(APPEND DRIVER_EXTRA_COMPILE_DEFINITIONS MY_DEFINE=1)
list(APPEND DRIVER_EXTRA_COMPILE_OPTIONS /wd4996)
list(APPEND DRIVER_EXTRA_LINK_OPTIONS /SECTION:INIT,d)
```

### 通过环境变量

所有 `DRIVER_*` 变量均可在运行 `build_driver.bat` 前设置：

```cmd
set DRIVER_OPTIMIZATION=/O2
set DRIVER_EXTRA_LIBS=ndis.lib;fwpkclnt.lib
build_driver.bat
```

### 主要选项

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `DRIVER_ENTRY_POINT` | `DriverEntry` | 内核驱动入口函数 |
| `DRIVER_OPTIMIZATION` | `/Od` | 优化级别：`/Od`、`/O1`、`/O2`、`/Ox` |
| `DRIVER_WARNING_LEVEL` | `4` | MSVC 警告等级（0–4） |
| `DRIVER_WARNINGS_AS_ERRORS` | `ON` | 警告视为错误 |
| `DRIVER_DISABLED_WARNINGS` | `4201;4324` | 禁用的警告编号 |
| `DRIVER_EXTRA_LIBS` | — | 额外链接的 WDK 库 |
| `DRIVER_EXTRA_INCLUDE_DIRS` | — | 额外的头文件搜索路径 |
| `DRIVER_EXTRA_COMPILE_DEFINITIONS` | — | 额外的预处理器宏定义 |
| `DRIVER_EXTRA_COMPILE_OPTIONS` | — | 额外的编译器参数 |
| `DRIVER_EXTRA_LINK_OPTIONS` | — | 额外的链接器参数 |
| `CMAKE_GENERATOR_NAME` | 自动检测 | 覆盖 CMake 生成器 |

## VS Code 配置

```cmd
setup_vscode.bat          # 默认 x64
setup_vscode.bat arm64    # ARM64 IntelliSense
```

生成 `.vscode/c_cpp_properties.json` 和 `.vscode/settings.json`，自动配置 WDK 头文件路径和编译器设置。
