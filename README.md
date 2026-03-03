# EphemerisKit

统一天文计算库（Swift 6.0+），按两大模块组织：
- `EphemerisKitSolarSystem`：太阳系内目标（当前已完整提供太阳位置/事件）
- `EphemerisKitDeepSky`：深空星体（输入 RA/Dec）

对外统一入口：`EphemerisKit`。

## 设计思路（统一）

- 统一输入模型：`Date + GeoCoordinate + TimeZone(仅日事件)`
- 统一事件语义：`RiseSetEvents`
  - `.normal / .riseOnly / .setOnly / .polarDay / .polarNight`
- 统一数值策略：
  - 三角域 clamp
  - 粗采样 + 二分法求根
  - 地平线 epsilon 容差

## 模块结构

- `EphemerisKitCore`
  - 公共类型：`GeoCoordinate`、`RiseSetEvents`、`DayType`
  - 公共工具：角度/时间工具、统一事件求解器 `EventSolver`
- `EphemerisKitSolarSystem`
  - `SolarCalculator`
- `EphemerisKitDeepSky`
  - `EquatorialCoordinate`
  - `DeepSkyCalculator`
- `EphemerisKit`
  - 聚合导出 Core + SolarSystem + DeepSky

## 使用示例

```swift
import EphemerisKit

let solar = SolarCalculator()
let tokyo = GeoCoordinate(latitude: 35.6895, longitude: 139.6917)
let instant = ISO8601DateFormatter().date(from: "2026-06-21T12:00:00Z")!

let p = solar.position(at: instant, coordinate: tokyo)
let e = solar.events(onLocalDayOf: instant, coordinate: tokyo, in: TimeZone(identifier: "Asia/Tokyo")!)
print(p.altitude, p.azimuth, e.dayType)

let deepSky = DeepSkyCalculator()
let polaris = EquatorialCoordinate(rightAscensionHours: 2.5303, declinationDegrees: 89.2641)
let ds = deepSky.position(at: instant, coordinate: tokyo, equatorial: polaris)
print(ds.horizontal.altitude, ds.horizontal.azimuth)
```

## 测试完整性

- 太阳测试：
  - A/C/E 固定时刻
  - 普通城市参考数据（在线校验数据夹具）
  - 极昼/极夜/单事件日
  - 方向映射、坐标安全初始化
- 深空测试：
  - Polaris 在纽约：`polarDay`
  - Acrux 在纽约：`polarNight`
  - Sirius 在纽约：`normal`（有 rise/set）
  - 深空位置输出范围校验

## 运行

```bash
cd /Users/xgz/Desktop/SolarEphemerisKit
swift run EphemerisDemo
swift test
```
