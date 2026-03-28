# Scarecrow — 敌机角色技能设计

> 版本: v0.1
> 定位: 测试用沙包角色（训练靶）

---

## 一、角色概况

| 项目 | 值 |
|------|-----|
| 名称 | Scarecrow（稻草人） |
| 类型 | 敌机（测试用） |
| 用途 | 供玩家测试技能、连锁、Build 等机制的无威胁靶标 |
| 反制宝石外观 | 稻草束，素材见 `Scarecrow_token.png` |
| 反制宝石素材 | `assets/image/Scarecrow/Scarecrow_token.png` |
| 立绘资源 | `assets/image/Scarecrow/` |

---

## 二、基础属性

| 属性 | 字段 | 值 | 说明 |
|------|------|-----|------|
| 生命值 | `HP` | `math.huge`（无限） | 永远不会被击败 |
| 攻击力 | `ATK` | 0 | 不造成任何伤害 |
| 反制形态 | `counter_gem_shape` | 稻草束 | 棋盘上的反制宝石外观 |
| 反制效果 | `counter_effect` | 无 | 消除反制宝石不产生任何效果 |

---

## 三、技能定义

### 3.1 充能技能 —「摇摇晃晃」

| 项目 | 值 |
|------|-----|
| 充能上限 | 3 回合 |
| 触发方式 | 充满后自动释放 |

#### 效果

无。稻草人晃了晃身体，什么也没发生。

#### 充能特效

尽管技能本身无效果，充能圆圈仍正常运作，用于测试和验证敌方技能充能 UI：

| 充能进度 | 表现 |
|---------|------|
| 1/3 | 圆圈填充 1/3，稻草人微微摇动 |
| 2/3 | 圆圈填充 2/3，稻草人摇晃幅度增大 |
| 3/3（释放） | 圆圈满，播放释放动画 → 稻草人大幅晃动后恢复原位 → 充能归零 |

---

## 四、敌方回合流程

1. **普通攻击**：造成 0 伤害（无事发生）
2. **「摇摇晃晃」充能 +1**
3. **释放判定**：充满后自动释放（无效果）→ 充能归零

---

## 五、数据结构（代码参考）

```lua
Scarecrow = {
    name = "Scarecrow",
    type = "enemy",
    is_test = true,

    HP  = math.huge,
    ATK = 0,

    counter_gem_shape  = "straw_bundle",
    counter_effect     = nil,

    sprite = {
        phase1 = "image/Scarecrow/Scarecrow_1.png",
        phase2 = "image/Scarecrow/Scarecrow_2.png",
        phase3 = "image/Scarecrow/Scarecrow_3.png",
        avatar = "image/Scarecrow/Scarecrow_Avatar.png",
        token  = "image/Scarecrow/Scarecrow_token.png",
    },

    skills = {
        {
            name        = "摇摇晃晃",
            description = "稻草人晃了晃身体，什么也没发生。",
            max_charge  = 3,
            effect      = nil,
        },
    },

    passives = {},
}
```
