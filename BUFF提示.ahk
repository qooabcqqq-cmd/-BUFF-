if !A_IsAdmin {
    Run *RunAs "%A_ScriptFullpath%"
    ExitApp
}

#SingleInstance Force
SetWorkingDir %A_ScriptDir%
OnMessage(0x200, "WM_MOUSEMOVE")

; --- 程式啟動提醒 ---
MsgBox, 4160, 載入完成, 直接勾選技能即可設定按鍵與時間。

; --- 視覺風格 ---
IconSize := 40, Spacing := 10, KeyTextHeight := 15
BgColor := "252525", BtnNormalColor := "383838", TextColor := "FFFFFF", HighlightColor := "000000"
BtnHoverColor := "454545"

; --- 全域狀態 ---
Global ConfigSkills := {}, ActiveBuffs := {}, TimerHwnds := {}, TimerBgHwnds := {}, TimerPicHwnds := {}, KeyHwnds := {}, RegisteredHotkeys := [], LoadCount := 0
Global FlashTracker := {}
Global NotifyX, NotifyY, NotifySize, NotifyW, NotifyH
Global StartX, StartY
Global ID_BG := 0
Global ShowChineseNotify := 1
Global ShowThreshold := 10
Global NotifyDuration := 4
Global ConfigPath := A_ScriptDir . "\config.ini"

; --- 讀取 Config.ini 設定 ---
IniRead, NotifyX, %ConfigPath%, Position, X, % (A_ScreenWidth - 400) / 2
IniRead, NotifyY, %ConfigPath%, Position, Y, % (A_ScreenHeight / 2) - 100
IniRead, NotifySize, %ConfigPath%, Position, FontSize, 20
IniRead, StartX, %ConfigPath%, Position, BuffX, 600
IniRead, StartY, %ConfigPath%, Position, BuffY, 150
IniRead, ShowChineseNotify, %ConfigPath%, Selection, ShowChineseNotify, 1
IniRead, ShowThreshold, %ConfigPath%, Selection, ShowThreshold, 10
IniRead, NotifyDuration, %ConfigPath%, Selection, NotifyDuration, 4

; 從 INI 讀取技能設定
if (FileExist(ConfigPath)) {
    FileObj := FileOpen(ConfigPath, "r", "UTF-8")
    if (IsObject(FileObj)) {
        FileContent := FileObj.Read(), FileObj.Close()
        CurrentSection := ""
        Loop, Parse, FileContent, `n, `r
        {
            line := Trim(A_LoopField)
            if (line = "" || SubStr(line, 1, 1) = ";")
                continue
            if (SubStr(line, 1, 1) = "[" && SubStr(line, 0) = "]") {
                CurrentSection := SubStr(line, 2, StrLen(line) - 2)
                continue
            }
            if (CurrentSection != "Position" && CurrentSection != "Selection" && CurrentSection != "Timers" && InStr(line, "=")) {
                p := InStr(line, "=")
                sName := Trim(SubStr(line, 1, p-1))
                sVal := Trim(SubStr(line, p+1))
                sKey := InStr(sVal, "=") ? StrSplit(sVal, "=")[1] : sVal
                sSec := InStr(sVal, "=") ? StrSplit(sVal, "=")[2] : 60
                if (sName != "")
                    ConfigSkills[CurrentSection . "_" . sName] := {key: sKey, time: sSec}
            }
        }
    }
}

; --- 初始化提醒 GUI ---
NotifyW := NotifySize * 25
NotifyH := NotifySize * 3.5
Gui, Notify: New, +AlwaysOnTop -Caption +ToolWindow +LastFound +HwndID_Notify +Owner
Gui, Notify: Color, 000000
WinSet, Transparent, 180
Gui, Notify: Font, s%NotifySize% Bold cWhite, Microsoft JhengHei
Gui, Notify: Add, Text, vNotifyMsg x0 y0 w%NotifyW% h%NotifyH% Center +0x201 gDragNotify,
Gui, Notify: Show, x%NotifyX% y%NotifyY% w%NotifyW% h%NotifyH% Hide

; --- 職業與技能清單 ---
Classes := ["英雄", "聖騎士", "黑騎士", "主教", "火毒大魔導", "冰雷大魔導", "箭神", "神射手", "夜使者", "暗影神偷", "槍神", "拳霸", "消耗品"]
Prefixes := ["HE", "PA", "DK", "BS", "FP", "IL", "BM", "MM", "NL", "SH", "CO", "BU", "BF"]
Skills_HE := ["反射之盾", "自身強化", "快速之斧", "快速之劍", "格擋", "鬥氣集中", "楓葉祝福", "激勵"]
Skills_PA := ["反射之盾", "自身強化", "快速之棍", "快速之劍", "格擋", "楓葉祝福", "聖靈之棍", "聖靈之劍", "魔防消除"]
Skills_DK := ["力量消除", "自身強化", "快速之矛", "快速之槍", "格擋", "神聖之火", "黑暗力量", "楓葉祝福", "禦魔陣", "龍之魂"]
Skills_BS := ["天使祝福", "召喚神龍", "神聖之光", "神聖祈禱", "楓葉祝福", "聖盾護鎧", "聖龍召喚", "魔力之盾", "魔力無限", "魔心防禦", "魔法反射"]
Skills_FP := ["魔心防禦", "魔法反射", "召喚冰龍", "楓葉祝福", "極速詠唱", "精神強化", "魔力之盾", "魔力無限", "魔力激發"]
Skills_IL := ["召喚火炎神", "楓葉祝福", "極速詠唱", "精神強化", "魔力之盾", "魔力無限", "魔力激發", "魔心防禦", "魔法反射"]
Skills_BM := ["快速之箭", "無形之箭", "集中術", "會心之眼", "楓葉祝福", "銀鷹召喚"]
Skills_MM := ["召喚銀隼", "快速之孥", "金鷹召喚", "無形之箭", "集中術", "黑暗狙擊", "會心之眼", "楓葉祝福"]
Skills_NL := ["幸運術", "速度激發", "無形鏢", "楓葉祝福", "極速暗殺", "影身術", "隱身術"]
Skills_SH := ["血魔轉換", "快速之刀", "速度激發", "楓葉祝福", "楓葉護盾", "隱身術"]
Skills_CO := ["迅雷再起", "海鷗突擊隊", "章魚炮台", "炮台章魚王", "楓葉祝福", "衝鋒"]
Skills_BU := ["致命快打", "時間置換", "鬥神降世", "鬥氣附體", "最終極速", "楓葉祝福", "蓄能激發", "衝鋒"]
Skills_BF := ["心跳停止糖", "日式炒麵", "加量章魚燒", "妖精的蜂蜜", "攻擊藥水", "命中藥丸", "命中藥水", "法師藥水", "泡泡糖", "青熊湯", "南瓜太妃棒棒糖", "按摩油", "枯木樹液", "疼痛舒緩劑", "敏捷藥丸", "敏捷藥水", "章魚燒", "蛇尾湯", "通明丸", "速度藥丸", "速度藥水", "雪花", "楓葉棒棒糖", "劍士藥水", "暴龍之肉", "暴龍之血", "賢者藥水", "龍寶寶的副食品", "雙份日式炒麵", "魔力藥丸"]

CurrentClass := "英雄"

; --- 主介面 ---
Gui, Main: New, +AlwaysOnTop -MaximizeBox +Owner, [ 阿泰爾職業助手 Pro ]
Gui, Main: Color, %BgColor%
Gui, Main: Font, s10 c%TextColor%, Microsoft JhengHei
Gui, Main: Add, Text, x0 y15 w440 Center, [ 阿泰爾職業助手 ]

; 生成職業按鈕
Loop, 13 {
    col := Mod(A_Index-1, 6) * 70 + 12, row := (A_Index <= 6) ? 75 : (A_Index <= 12) ? 110 : 145
    Gui, Main: Add, Progress, x%col% y%row% w66 h30 Background%BtnNormalColor% Disabled +HwndhBtnBg%A_Index%
    
    Pre := Prefixes[A_Index]
    HasAnyChecked := false
    For i, SkillName in Skills_%Pre% {
        IniRead, isSaved, %ConfigPath%, Selection, %Pre%_%SkillName%, 0
        if (isSaved = 1) {
            HasAnyChecked := true
            break
        }
    }
    
    BtnStyle := HasAnyChecked ? "cRed Bold" : "c" . TextColor
    Gui, Main: Font, s10 %BtnStyle%, Microsoft JhengHei
    Gui, Main: Add, Text, x%col% y%row% w66 h30 BackgroundTrans Center +0x200 gSwitchClass +HwndhBtnTxt%A_Index%, % Classes[A_Index]
}

Gui, Main: Font, s10 c%TextColor%, Microsoft JhengHei
Gui, Main: Add, GroupBox, x15 y185 w410 h265 vSkillGroup, 技能監控 (目前：英雄)

; 生成所有技能 Checkbox
Loop, 13 {
    idx := A_Index, Pre := Prefixes[idx], List := Skills_%Pre%
    For i, SkillName in List {
        col := (Pre="BF") ? ((i<=10)?35:(i<=20)?165:295) : ((i>5)?220:40)
        row := (Pre="BF") ? (220+(Mod(i-1,10)*22)) : (220+(i>5?(i-6)*35:(i-1)*35))
        isHidden := (idx=1) ? "" : "Hidden"
        
        IniRead, SavedState, %ConfigPath%, Selection, %Pre%_%SkillName%, 0
        State := (SavedState = 1) ? "Checked" : ""
        
        if (SavedState = 1)
            Gui, Main: Font, s10 Bold cRed
        else
            Gui, Main: Font, s10 Normal c%TextColor%
            
        Gui, Main: Add, Checkbox, x%col% y%row% vCheck_%Pre%_%i% +HwndHwnd_%Pre%_%i% %isHidden% %State% gPopSetting, %SkillName%
    }
}

; --- 設定區 ---
Gui, Main: Font, s10 Bold cYellow
Gui, Main: Add, Checkbox, x15 y455 vShowChineseNotify Checked%ShowChineseNotify% gSaveSelection, 啟動中文彈窗提示
Gui, Main: Add, Text, x200 y455, 彈窗/閃爍：
Gui, Main: Add, Edit, x280 y452 w35 h22 cBlack vShowThreshold gSaveSelection, %ShowThreshold%
Gui, Main: Add, Text, x320 y455, 彈窗停留：
Gui, Main: Add, Edit, x385 y452 w40 h22 cBlack vNotifyDuration gSaveSelection, %NotifyDuration%

Gui, Main: Font, s10 Bold c%TextColor%
Gui, Main: Add, Progress, x15 y485 w100 h40 Background%BtnNormalColor% Disabled +HwndhBtnBg14
Gui, Main: Add, Text, x15 y485 w100 h40 BackgroundTrans Center +0x201 gStartBuff +HwndhBtnTxt14, 啟動 (F1)
Gui, Main: Add, Progress, x120 y485 w100 h40 Background%BtnNormalColor% Disabled +HwndhBtnBg15
Gui, Main: Add, Text, x120 y485 w100 h40 BackgroundTrans Center +0x201 gClearPage +HwndhBtnTxt15, 清除本頁
Gui, Main: Add, Progress, x225 y485 w100 h40 Background%BtnNormalColor% Disabled +HwndhBtnBg16
Gui, Main: Add, Text, x225 y485 w100 h40 BackgroundTrans Center +0x201 gClearAll +HwndhBtnTxt16, 全部取消
Gui, Main: Add, Progress, x330 y485 w100 h40 Background%BtnNormalColor% Disabled +HwndhBtnBg17
Gui, Main: Add, Text, x330 y485 w100 h40 BackgroundTrans Center +0x201 gStopBuff +HwndhBtnTxt17, 停止 (F2)

Gui, Main: Add, Progress, x15 y530 w155 h35 Background%BtnNormalColor% Disabled +HwndhBtnBg18
Gui, Main: Add, Text, x15 y530 w155 h35 BackgroundTrans Center +0x201 gAdjustPosition +HwndhBtnTxt18, 調整座標位置
Gui, Main: Add, Progress, x175 y530 w80 h35 Background%BtnNormalColor% Disabled +HwndhBtnBg19
Gui, Main: Add, Text, x175 y530 w80 h35 BackgroundTrans Center +0x201 gFontSizeUp +HwndhBtnTxt19, 字體 +
Gui, Main: Add, Progress, x260 y530 w80 h35 Background%BtnNormalColor% Disabled +HwndhBtnBg20
Gui, Main: Add, Text, x260 y530 w80 h35 BackgroundTrans Center +0x201 gFontSizeDown +HwndhBtnTxt20, 字體 -

Gui, Main: Font, s10 Bold cRed
Gui, Main: Add, Progress, x345 y530 w85 h35 Background%BtnNormalColor% Disabled +HwndhBtnBg21
Gui, Main: Add, Text, x345 y530 w85 h35 BackgroundTrans Center +0x201 gExitSafe +HwndhBtnTxt21, 退出程式

Gui, Main: Font, s8 Normal cGray
Gui, Main: Add, Text, x15 y565 w100, BY：小柚
Gui, Main: Add, Text, x330 y565 w100 Right, 版本 1.1

Gui, Main: Show, w440 h590, Artale_Assistant_Pro
return

; --- 設定視窗 ---
PopSetting:
    Gui, Main: Submit, NoHide
    VarName := A_GuiControl
    RegExMatch(VarName, "Check_([A-Z]+)_(\d+)", Match)
    TempPre := Match1, TempIdx := Match2
    
    TargetClassIdx := 0
    Loop, 13 {
        if (Prefixes[A_Index] = TempPre) {
            TargetClass := Classes[A_Index]
            TargetClassIdx := A_Index
            break
        }
    }
    TempSkillName := Skills_%TempPre%[TempIdx]
    FullKey := TargetClass . "_" . TempSkillName
    
    if (%VarName% = 0) {
        hCkb := Hwnd_%TempPre%_%TempIdx%
        Gui, Main: Font, s10 Normal c%TextColor%
        GuiControl, Main: Font, %hCkb%
        GuiControl, MoveDraw, %hCkb%
        
        AnyChecked := false
        For i, sName in Skills_%TempPre% {
            GuiControlGet, isChecked, Main:, Check_%TempPre%_%A_Index%
            if (isChecked) {
                AnyChecked := true
                break
            }
        }
        
        if (!AnyChecked) {
            hBtnTxt := hBtnTxt%TargetClassIdx%
            Gui, Main: Font, s10 Normal c%TextColor%
            GuiControl, Main: Font, %hBtnTxt%
            GuiControl, MoveDraw, %hBtnTxt%
        }
        
        GoSub, SaveSelection
        return
    }

    sData := ConfigSkills[FullKey]
    DefaultKey := (sData.key = "Key" || sData.key = "") ? "" : sData.key
    DefaultTime := (sData.time = "") ? 60 : sData.time

    Gui, Setting: New, +AlwaysOnTop -MinimizeBox +OwnerMain, 技能設定： %TempSkillName%
    Gui, Setting: Color, 333333
    Gui, Setting: Font, s10 cWhite, Microsoft JhengHei
    Gui, Setting: Add, Text,, 請在下方框內按下鍵盤按鍵：
    Gui, Setting: Add, Hotkey, vNewKey w150 cBlack, %DefaultKey%
    Gui, Setting: Add, Text,, 持續秒數:
    Gui, Setting: Add, Edit, vNewTime w150 cBlack Number, %DefaultTime%
    Gui, Setting: Add, Button, gSaveSkillSetting w150 h30 Default, 儲存設定
    Gui, Setting: Show, w180 h200
return

SaveSkillSetting:
    Gui, Setting: Submit
    if (NewKey = "" || NewTime = "") {
        MsgBox, 4144, 錯誤, 按鍵與秒數不可為空！
        GuiControl, Main:, Check_%TempPre%_%TempIdx%, 0
        return
    }
    
    FullKey := TargetClass . "_" . TempSkillName
    ConfigSkills[FullKey] := {key: NewKey, time: NewTime}
    IniWrite, % NewKey . "=" . NewTime, %ConfigPath%, %TargetClass%, %TempSkillName%
    
    hCkb := Hwnd_%TempPre%_%TempIdx%
    Gui, Main: Font, s10 Bold cRed
    GuiControl, Main: Font, %hCkb%
    GuiControl, MoveDraw, %hCkb%
    
    hBtnTxt := hBtnTxt%TargetClassIdx%
    Gui, Main: Font, s10 cRed Bold
    GuiControl, Main: Font, %hBtnTxt%
    GuiControl, MoveDraw, %hBtnTxt%
    
    Gui, Setting: Destroy
    GoSub, SaveSelection
return

SettingGuiClose:
    GuiControl, Main:, Check_%TempPre%_%TempIdx%, 0
    Gui, Setting: Destroy
return

SaveSelection:
    Gui, Main: Submit, NoHide
    IniWrite, %ShowChineseNotify%, %ConfigPath%, Selection, ShowChineseNotify
    IniWrite, %ShowThreshold%, %ConfigPath%, Selection, ShowThreshold
    IniWrite, %NotifyDuration%, %ConfigPath%, Selection, NotifyDuration
    Loop, 13 {
        idx := A_Index, pre := Prefixes[idx], skills := Skills_%pre%
        For i, sName in skills {
            val := Check_%pre%_%i%
            IniWrite, %val%, %ConfigPath%, Selection, %pre%_%sName%
        }
    }
return

ExitSafe:
    GoSub, SaveSelection
    GoSub, SavePosition
    GoSub, SaveBuffPosition
    ExitApp
return

MainGuiClose:
    GoSub, SaveSelection
    GoSub, SavePosition
    GoSub, SaveBuffPosition
    ExitApp
return

F1::GoSub, StartBuff
F2::GoSub, StopBuff

AdjustPosition:
    Gui, Main: -AlwaysOnTop
    GuiControl, Notify:, NotifyMsg, [ 測試預覽 ] 請拖動我到定位
    Gui, Notify: +AlwaysOnTop
    Gui, Notify: Show, x%NotifyX% y%NotifyY% w%NotifyW% h%NotifyH%
    MsgBox, 4160, 調整模式, 現在可以拖動提醒框了。調整好後按「確定」。
    GoSub, SavePosition
    Gui, Notify: Hide
    Gui, Main: +AlwaysOnTop
return

FontSizeUp:
    NotifySize += 2
    GoSub, ApplyFontSize
return

FontSizeDown:
    NotifySize := (NotifySize > 10) ? NotifySize - 2 : 10
    GoSub, ApplyFontSize
return

ApplyFontSize:
    NotifyW := NotifySize * 25
    NotifyH := NotifySize * 3.5
    Gui, Notify: Font, s%NotifySize% Bold cWhite
    GuiControl, Notify: Font, NotifyMsg
    GuiControl, Notify: Move, NotifyMsg, w%NotifyW% h%NotifyH%
    GuiControl, Notify:, NotifyMsg, 當前字體：%NotifySize%
    Gui, Notify: Show, x%NotifyX% y%NotifyY% w%NotifyW% h%NotifyH% NoActivate
    IniWrite, %NotifySize%, %ConfigPath%, Position, FontSize
    SetTimer, HideNotify, -2000
return

SavePosition:
    WinGetPos, curX, curY,,, ahk_id %ID_Notify%
    if (curX != "" && curY != "") {
        NotifyX := curX, NotifyY := curY
        IniWrite, %NotifyX%, %ConfigPath%, Position, X
        IniWrite, %NotifyY%, %ConfigPath%, Position, Y
    }
return

SaveBuffPosition:
    if (ID_BG) {
        WinGetPos, curBX, curBY,,, ahk_id %ID_BG%
        if (curBX != "" && curBY != "") {
            StartX := curBX, StartY := curBY
            IniWrite, %StartX%, %ConfigPath%, Position, BuffX
            IniWrite, %StartY%, %ConfigPath%, Position, BuffY
        }
    }
return

DragNotify:
    PostMessage, 0xA1, 2,,, ahk_id %ID_Notify%
    KeyWait, LButton
    GoSub, SavePosition
return

StartBuff:
    GoSub, SaveSelection
    Gui, Main: Submit, NoHide
    if (ID_BG) {
        Gui, BuffBG: Destroy
        Gui, BuffIcons: Destroy
    }
  
    for each, key in RegisteredHotkeys
        Hotkey, %key%, Off, UseErrorLevel
    RegisteredHotkeys := [], ActiveBuffs := {}, SelectedPaths := [], SelectedNames := [], MissingFiles := "", FlashTracker := {}
    
    Loop, 13 {
        idx := A_Index, pre := Prefixes[idx], className := Classes[idx], skills := Skills_%pre%
        For i, sName in skills {
            if (Check_%pre%_%i% = 1) {
                path := A_ScriptDir . "\" . className . "\" . sName . ".png"
                if (FileExist(path)) {
                    fullKey := className . "_" . sName
                    SelectedPaths.Push(path), SelectedNames.Push(fullKey)
                    triggerKey := ConfigSkills[fullKey].key
                    if (triggerKey != "" && triggerKey != "Key") {
                        boundFunc := Func("TriggerTimer").Bind(fullKey)
                        Hotkey, ~*%triggerKey%, %boundFunc%, On UseErrorLevel
                        RegisteredHotkeys.Push("~*" . triggerKey)
                    }
                } else MissingFiles .= path . "`n"
            }
        }
    }
    if (MissingFiles != "") {
        MsgBox, 4112, 檔案遺失, 找不到圖片：`n%MissingFiles%
        return
    }
    if (SelectedPaths.Length() = 0) {
        MsgBox, 4160, 提示, 請先勾選要啟動的技能！
        return
    }

    TotalIcons := SelectedPaths.Length(), MaxCols := 10, NumRows := Ceil(TotalIcons/MaxCols)
  
    CurrentCols := (TotalIcons>MaxCols)?MaxCols:TotalIcons
    BarWidth := (CurrentCols*IconSize)+((CurrentCols+1)*Spacing)
    BarHeight := (NumRows*(IconSize+KeyTextHeight+5))+((NumRows+1)*Spacing)
    
    Gui, BuffBG: New, +AlwaysOnTop -Caption +ToolWindow +HwndID_BG +LastFound
    Gui, BuffBG: Color, 1A1A1A
    Gui, BuffBG: Show, x%StartX% y%StartY% w%BarWidth% h%BarHeight% NoActivate
    WinSet, Region, 0-0 w%BarWidth% h%BarHeight% R15-15
    
    Gui, BuffIcons: New, +AlwaysOnTop -Caption +ToolWindow +HwndID_Icons +LastFound +E0x80000
    Gui, BuffIcons: Color, 020202
    WinSet, TransColor, 020202

    For index, imgPath in SelectedPaths {
        sKeyName := SelectedNames[index]
        triggerKey := ConfigSkills[sKeyName].key
        colIdx := Mod(index-1, MaxCols), rowIdx := Floor((index-1)/MaxCols)
        curX := Spacing+colIdx*(IconSize+Spacing)
        curY := Spacing+rowIdx*(IconSize+Spacing+KeyTextHeight+5)
        
        Gui, BuffIcons: Add, Progress, x%curX% y%curY% w%IconSize% h%IconSize% Background1A1A1A Disabled +HwndhBg
        TimerBgHwnds[sKeyName] := hBg
        Gui, BuffIcons: Add, Picture, x%curX% y%curY% w%IconSize% h%IconSize% BackgroundTrans gDragGui +HwndhPic, %imgPath%
        TimerPicHwnds[sKeyName] := hPic
        
        Gui, BuffIcons: Font, s16 Bold cRed, Microsoft JhengHei
        Gui, BuffIcons: Add, Text, x%curX% y%curY% w%IconSize% h%IconSize% BackgroundTrans Center +0x201 +HwndhText
        TimerHwnds[sKeyName] := hText
        
        Gui, BuffIcons: Font, s9 Bold cWhite, Microsoft JhengHei
        yPos := curY + IconSize + 2
        Gui, BuffIcons: Add, Text, x%curX% y%yPos% w%IconSize% h%KeyTextHeight% BackgroundTrans Center +HwndhKey, % triggerKey
        KeyHwnds[sKeyName] := hKey
    }
    DllCall("SetParent", "ptr", ID_Icons, "ptr", ID_BG)
    Gui, BuffIcons: Show, x0 y0 w%BarWidth% h%BarHeight% NoActivate
    SetTimer, UpdateCountdown, 1000
return

TriggerTimer(fullKey) {
    ActiveBuffs[fullKey] := ConfigSkills[fullKey].time
    FlashTracker.Delete(fullKey)
    hBg := TimerBgHwnds[fullKey], hTxt := TimerHwnds[fullKey], hPic := TimerPicHwnds[fullKey]
    GuiControl, BuffIcons: Show, %hPic%
    GuiControl, BuffIcons:+Background808080, %hBg%
    GuiControl, BuffIcons:, %hTxt%, % ActiveBuffs[fullKey]
}

UpdateCountdown:
    for fullKey, remTime in ActiveBuffs {
        hTxt := TimerHwnds[fullKey], hBg := TimerBgHwnds[fullKey], hPic := TimerPicHwnds[fullKey]
        if (remTime > 0) {
            ActiveBuffs[fullKey] -= 1
            cur := ActiveBuffs[fullKey]
            GuiControl, BuffIcons:, %hTxt%, % cur
            
            if (cur = ShowThreshold && ShowChineseNotify = 1) {
                SkillNameOnly := StrSplit(fullKey, "_")[2]
                GuiControl, Notify:, NotifyMsg, (%SkillNameOnly% 技能剩餘 %cur% 秒)
                Gui, Notify: +AlwaysOnTop
                Gui, Notify: Show, x%NotifyX% y%NotifyY% NoActivate
                HideTime := NotifyDuration * -1000
                SetTimer, HideNotify, %HideTime%
            }
            
            if (cur <= ShowThreshold) {
                if (!FlashTracker.HasKey(fullKey))
                    FlashTracker[fullKey] := 0
                if (FlashTracker[fullKey] < 3) {
                    if (Mod(cur, 2) = 1) {
                        GuiControl, BuffIcons: Hide, %hPic%
                        GuiControl, BuffIcons:+BackgroundRed, %hBg%
                    } else {
                        GuiControl, BuffIcons: Show, %hPic%
                        GuiControl, BuffIcons:+Background808080, %hBg%
                        FlashTracker[fullKey] += 1
                    }
                }
            }
        } else {
            ActiveBuffs.Delete(fullKey)
            FlashTracker.Delete(fullKey)
            GuiControl, BuffIcons: Show, %hPic%
            GuiControl, BuffIcons:, %hTxt%, % ""
            GuiControl, BuffIcons:+Background1A1A1A, %hBg%
        }
    }
return

HideNotify:
    Gui, Notify: Hide
return

StopBuff:
    SetTimer, UpdateCountdown, Off
    Gui, Notify: Hide
    if (ID_BG) {
        GoSub, SaveBuffPosition
        Gui, BuffBG: Destroy
        Gui, BuffIcons: Destroy
        ID_BG := 0
    }
    GoSub, SavePosition
return

WM_MOUSEMOVE(wParam, lParam, msg, hwnd) {
    Global
    Static CurrHover := 0
    Loop, 21 {
        if (hwnd = hBtnTxt%A_Index% or hwnd = hBtnBg%A_Index%) {
            if (CurrHover != A_Index) {
                GuiControl, +Background%BtnHoverColor%, % hBtnBg%A_Index%
                GuiControl, MoveDraw, % hBtnTxt%A_Index%
                if (CurrHover > 0) {
                    GuiControl, +Background%BtnNormalColor%, % hBtnBg%CurrHover%
                    GuiControl, MoveDraw, % hBtnTxt%CurrHover%
                 }
                CurrHover := A_Index
            }
            return
        }
    }
    if (CurrHover > 0) {
        GuiControl, +Background%BtnNormalColor%, % hBtnBg%CurrHover%
        GuiControl, MoveDraw, % hBtnTxt%CurrHover%
         CurrHover := 0
    }
}

SwitchClass:
    SelectedClass := A_GuiControl
    if (SelectedClass = CurrentClass)
        return
    GuiControl,, SkillGroup, 技能監控 (目前：%SelectedClass%)
    For i, Name in Classes {
        pre := Prefixes[i]
        if (Name = CurrentClass)
            Loop, 40
                 GuiControl, Hide, % Hwnd_%pre%_%A_Index%
        if (Name = SelectedClass)
            Loop, 40
                 GuiControl, Show, % Hwnd_%pre%_%A_Index%
    }
    CurrentClass := SelectedClass
return

ClearPage:
    For i, Name in Classes {
        if (Name = CurrentClass) {
            pre := Prefixes[i]
            Loop, 40 {
                GuiControl,, Check_%pre%_%A_Index%, 0
                hCkb := Hwnd_%pre%_%A_Index%
                Gui, Main: Font, s10 Normal c%TextColor%
                GuiControl, Main: Font, %hCkb%
                GuiControl, MoveDraw, %hCkb%
            }
            hBtnTxt := hBtnTxt%i%
            Gui, Main: Font, s10 Normal c%TextColor%
            GuiControl, Main: Font, %hBtnTxt%
            GuiControl, MoveDraw, %hBtnTxt%
        }
    }
return

ClearAll:
    Loop, 13 {
        Pre := Prefixes[A_Index]
        Loop, 40 {
             GuiControl,, Check_%Pre%_%A_Index%, 0
             hCkb := Hwnd_%Pre%_%A_Index%
             Gui, Main: Font, s10 Normal c%TextColor%
             GuiControl, Main: Font, %hCkb%
             GuiControl, MoveDraw, %hCkb%
        }
        hBtnTxt := hBtnTxt%A_Index%
        Gui, Main: Font, s10 Normal c%TextColor%
        GuiControl, Main: Font, %hBtnTxt%
        GuiControl, MoveDraw, %hBtnTxt%
    }
return

DragGui:
    PostMessage, 0xA1, 2,,, ahk_id %ID_BG%
    KeyWait, LButton
    GoSub, SaveBuffPosition
return