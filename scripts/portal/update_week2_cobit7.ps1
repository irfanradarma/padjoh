$ErrorActionPreference='Stop'
$journalRoot=(Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$root=(Resolve-Path (Join-Path $journalRoot '..\Audit SI')).Path
$work=Join-Path $journalRoot 'tmp\cobit-week2'
$source=Join-Path $work 'source.pptx'
$candidate=Join-Path $work 'candidate.pptx'
$render=Join-Path $work 'rendered'
$before=Join-Path $work 'before'
New-Item -ItemType Directory -Force $render,$before | Out-Null
$alreadyRunning=Get-Process POWERPNT -ErrorAction SilentlyContinue
$app=New-Object -ComObject PowerPoint.Application
$deck=$null
$launch='https://www.isaca.org/about-us/newsroom/press-releases/2026/isaca-launches-updated-cobit-7-with-enhanced-assessment-model-and-modern-digital-platform'
$framework='https://www.isaca.org/resources/cobit'
$faq='https://www.isaca.org/resources/news-and-trends/isaca-now-blog/2026/how-the-refreshed-framework-continues-to-evolve'
$timeline='https://audit-si.irfanradarma.my.id/Externals/COBIT_30-anniversary_timeline.pdf'

function Add-Text($slide,$name,$text,[single]$x,[single]$y,[single]$w,[single]$h,[single]$size=22,[bool]$bold=$false,[int]$color=0){
 $s=$slide.Shapes.AddTextbox(1,$x,$y,$w,$h);$s.Name=$name
 $s.TextFrame.MarginLeft=0;$s.TextFrame.MarginRight=0;$s.TextFrame.MarginTop=0;$s.TextFrame.MarginBottom=0
 $s.TextFrame.WordWrap=-1;$s.TextFrame.AutoSize=0;$s.TextFrame2.AutoSize=0
 $s.TextFrame.TextRange.Text=$text
 $s.TextFrame.TextRange.Font.Name='Segoe UI';$s.TextFrame.TextRange.Font.Size=$size
 $s.TextFrame.TextRange.Font.Bold=if($bold){-1}else{0};$s.TextFrame.TextRange.Font.Color.RGB=$color
 $s.TextFrame.TextRange.ParagraphFormat.Bullet.Visible=0
 $s.TextFrame.TextRange.ParagraphFormat.SpaceAfter=8
 $s.Width=$w;$s.Height=$h
 return $s
}
function Add-Note($slide,$cue,[string[]]$urls){
 $body=$slide.NotesPage.Shapes.Placeholders.Item(2)
 $body.TextFrame.TextRange.Text="Notes`r$cue`r`r`rSources`r"+($urls -join "`r")
 $body.TextFrame.TextRange.Paragraphs(1).Font.Bold=-1
 foreach($p in $body.TextFrame.TextRange.Paragraphs()){if($p.Text -eq "Sources`r"){$p.Font.Bold=-1}}
}
function Add-Source($slide,$text,$url){
 $s=Add-Text $slide 'Source footnote' $text 66 468 785 20 10 $false 6316128
 $s.ActionSettings.Item(1).Hyperlink.Address=$url
}
function New-Body($title,$index){
 # Duplicate the existing body slide, preserving its master, background, title font and footer.
 $range=$deck.Slides.Item(18).Duplicate();$s=$range.Item(1);$s.MoveTo($index)
 for($j=$s.Shapes.Count;$j -ge 1;$j--){
  $sh=$s.Shapes.Item($j)
  if($sh.Name -notin @('Title 1','Slide Number Placeholder 3')){$sh.Delete()}
 }
 $t=$s.Shapes.Item('Title 1');$t.TextFrame.TextRange.Text=$title;$t.Left=66;$t.Top=28.8;$t.Width=828;$t.Height=66
 $t.TextFrame.TextRange.Font.Name='Source Serif Pro Black';$t.TextFrame.TextRange.Font.Size=36;$t.TextFrame.TextRange.Font.Bold=0
 $t.TextFrame.TextRange.ParagraphFormat.Bullet.Visible=0
 return $s
}

try{
 $deck=$app.Presentations.Open($source,0,0,0)
 if($deck.Slides.Count -ne 61){throw 'Expected original 61-slide deck.'}
 if((Get-ChildItem $before -Filter 'slide-*.png').Count -ne 61){for($i=1;$i -le 61;$i++){$deck.Slides.Item($i).Export((Join-Path $before ('slide-{0:d2}.png' -f $i)),'PNG',1280,720)}}

 # 21: Reproduce the whole supplied infographic, including its original attribution.
 $s=New-Body 'COBIT timeline' 21
 $s.Shapes.Item('Title 1').Delete()
 $pic=$s.Shapes.AddPicture((Join-Path $work 'timeline-1.png'),0,-1,0,0,960,540);$pic.Name='ISACA historical timeline, complete supplied PDF'
 $pic.LockAspectRatio=0;$pic.Left=0;$pic.Top=0;$pic.Width=960;$pic.Height=540
 $pic.AlternativeText='ISACA historical COBIT timeline, 1995–2026. Complete infographic from the supplied PDF.'
 Add-Note $s 'Read the timeline from early control objectives to governance, tailored governance and the 2026 release. The next slide enlarges the main framework milestones. The complete original infographic remains here, with its copyright notice.' @($timeline,'https://www.isaca.org/resources/infographics/the-cobit-framework-timeline')

 # 22: Editable milestones for use in a classroom rather than reading fine print.
 $s=New-Body 'Thirty years of COBIT' 22
 [void](Add-Text $s 'Subtitle' 'Key framework milestones from the ISACA anniversary timeline' 66 105 828 32 20)
 $left=@(@('1996','First edition: control objectives for IT.'),@('1998','Second edition expands the control framework.'),@('2000','Third edition adds Management Guidelines.'),@('2005 / 2007','COBIT 4.0, then COBIT 4.1.'))
 $right=@(@('2012','COBIT 5 integrates COBIT 4.1, Val IT and Risk IT.'),@('2018','COBIT 2019 introduces design factors for tailoring.'),@('2019–2025','Focus areas and guidance on governing AI.'),@('2026','COBIT turns 30 and COBIT 7 arrives.'))
 for($i=0;$i -lt 4;$i++){
  $y=150+$i*75
  [void](Add-Text $s ('Year left '+$i) $left[$i][0] 66 $y 130 30 22 $true 10027008)
  [void](Add-Text $s ('Milestone left '+$i) $left[$i][1] 198 $y 263 65 20)
  [void](Add-Text $s ('Year right '+$i) $right[$i][0] 498 $y 125 30 22 $true 10027008)
  [void](Add-Text $s ('Milestone right '+$i) $right[$i][1] 630 $y 264 65 20)
 }
 Add-Source $s 'Source: ISACA, A Historical Timeline: The COBIT Framework (2026)' $timeline
 Add-Note $s 'Ask students how the scope changes as an enterprise relies more heavily on technology. COBIT 2019 is the product name, although ISACA published it in 2018.' @($timeline)

 # 23: Framework contents and changes in delivery and objectives.
 $s=New-Body 'Inside COBIT 7' 23
 [void](Add-Text $s 'Subtitle' 'ISACA launched the updated framework on 19 November 2026' 66 105 828 32 20)
 [void](Add-Text $s 'Panel heading sections' 'Five connected sections' 66 153 396 35 24 $true)
 [void](Add-Text $s 'Sections' "Introduction and Methodology`rGovernance and Management Objectives`rDesign Guide`rImplementation Guide`rGovernance Assessment and Performance Management Guide" 66 200 396 254 22)
 [void](Add-Text $s 'Panel heading changes' 'What changes in practice' 498 153 396 35 24 $true)
 [void](Add-Text $s 'Changes' "A connected digital platform makes related guidance easier to navigate.`r`rProcess activities expand, and organizational structures describe roles rather than tasks." 498 200 396 240 22)
 Add-Source $s 'Sources: ISACA, COBIT 7 framework and launch announcement (November 2026)' $framework
 Add-Note $s 'Explore the digital platform as a connected reference. An objectives list alone does not describe the whole governance system. Retain an explicit version label when choosing audit criteria.' @($framework,$launch)

 # 24: The updated design process, without inventing unpublished step names.
 $s=New-Body 'A simpler design workflow' 24
 [void](Add-Text $s 'Subtitle' 'The updated Design Guide reduces the workflow from four steps to three' 66 105 828 40 20)
 [void](Add-Text $s 'Panel heading old' 'COBIT 2019' 66 165 370 40 26 $true)
 [void](Add-Text $s 'Old workflow' '4 steps' 66 215 370 65 40 $true 10027008)
 [void](Add-Text $s 'Panel heading new' 'COBIT 7' 498 165 396 40 26 $true)
 [void](Add-Text $s 'New workflow' '3 steps' 498 215 396 65 40 $true 10027008)
 [void](Add-Text $s 'Design implications' "The toolkit uses design inputs to suggest achievement levels for objectives.`r`rScoring distinguishes current organizational conditions from future direction." 66 310 828 135 22)
 Add-Source $s 'Source: ISACA, COBIT 7 launch announcement, 19 November 2026' $launch
 Add-Note $s 'Explain why a shorter workflow still requires evidence about organizational priorities. This slide compares the published step counts and tooling, not an assumed list of step names.' @($launch)

 # 25: Official factor names plus clearly labelled classroom applications.
 $s=New-Body 'Two new design factors' 25
 [void](Add-Text $s 'Subtitle' 'COBIT 7 adds two factors to the design discussion' 66 105 828 32 20)
 [void](Add-Text $s 'Panel heading health' 'Organizational Health Context' 66 155 396 75 24 $true 10027008)
 [void](Add-Text $s 'Health example' "Illustrative audit question`r`rCould leadership turnover or unclear responsibilities affect the governance system?" 66 250 396 175 22)
 [void](Add-Text $s 'Panel heading data' 'Information/Data Management Strategies' 498 155 396 75 24 $true 10027008)
 [void](Add-Text $s 'Data example' "Illustrative audit question`r`rHow do fragmented records or inconsistent data ownership affect governance priorities?" 498 250 396 175 22)
 Add-Source $s 'Source: ISACA launch announcement. Questions are classroom examples, not official scoring.' $launch
 Add-Note $s 'The two headings are the official factor names. The questions illustrate audit reasoning and do not reproduce ISACA definitions, scales or scoring instructions.' @($launch)

 # 26: Modern risks and an audit application.
 $s=New-Body 'AI and cloud in governance' 26
 [void](Add-Text $s 'Panel heading framework' 'Updates in COBIT 7' 66 124 396 40 24 $true)
 [void](Add-Text $s 'Risk updates' "AI scenarios in the I&T Risk Profile.`r`rImplementation methods consider AI and cloud.`r`rIT-related issues include current AI and cybersecurity examples." 66 186 396 260 22)
 [void](Add-Text $s 'Panel heading case' 'Classroom example' 498 124 396 40 24 $true)
 [void](Add-Text $s 'AI case' "A bank adopts an AI assistant that reads customer records.`r`rAsk who approves its use, what data it can access, and how the bank monitors incorrect outputs." 498 186 396 260 22)
 Add-Source $s 'Source: ISACA, COBIT 7 launch announcement. Bank scenario is an illustration.' $launch
 Add-Note $s 'Ask students to separate a governance decision from a technical configuration. What evidence would support their answers: approvals, data-access rules, ownership and monitoring reports?' @($launch)

 # 27: Native editable table, aligned to the source deck's simple blue-and-white style.
 $s=New-Body 'Assessment at three levels' 27
 [void](Add-Text $s 'Subtitle' 'Choose the depth of assessment that fits the question being asked' 66 105 828 40 20)
 $table=$s.Shapes.AddTable(4,2,66,166,828,216).Table
 $table.Columns.Item(1).Width=235;$table.Columns.Item(2).Width=593
 $rows=@(@('Assessment','Classroom interpretation of the level'),@('Board-Level','Discuss governance gaps with leadership.'),@('High-Level','Review the governance system at a broader level.'),@('Detailed','Examine organizational components in greater depth.'))
 for($r=1;$r -le 4;$r++){
  $table.Rows.Item($r).Height=54
  for($c=1;$c -le 2;$c++){
   $cell=$table.Cell($r,$c).Shape;$cell.TextFrame.TextRange.Text=$rows[$r-1][$c-1]
   $cell.TextFrame.MarginLeft=12;$cell.TextFrame.MarginRight=12;$cell.TextFrame.MarginTop=8;$cell.TextFrame.MarginBottom=7
   $cell.TextFrame.TextRange.Font.Name='Segoe UI';$cell.TextFrame.TextRange.Font.Size=20
   $cell.TextFrame.TextRange.ParagraphFormat.SpaceAfter=0;$cell.TextFrame.TextRange.ParagraphFormat.Bullet.Visible=0
   $cell.Fill.ForeColor.RGB=if($r -eq 1){10027008}else{15790320}
   $cell.TextFrame.TextRange.Font.Color.RGB=if($r -eq 1){16777215}else{0}
   $cell.TextFrame.TextRange.Font.Bold=if($r -eq 1){-1}else{0}
  }
 }
 [void](Add-Text $s 'Assessment use' 'Use the results to establish a baseline and prioritize improvements.' 66 410 828 40 22)
 Add-Source $s 'Sources: ISACA, COBIT 7 framework and refreshed-framework FAQ (November 2026)' $framework
 Add-Note $s 'The level names come from ISACA. The second column is a classroom interpretation of assessment depth, not a statement of mandatory scope or official assessment questions. Assessment results support a baseline and an improvement roadmap.' @($framework,$faq)

 # 28: Rejoin the existing COBIT 2019 lesson without implying that its toolkit became COBIT 7.
 $s=New-Body 'COBIT 7 and this class' 28
 [void](Add-Text $s 'Panel heading continuity' 'What carries forward' 66 124 396 40 24 $true)
 [void](Add-Text $s 'Continuity' "COBIT 7 retains five domains and forty objectives.`r`rThe following models, Design Toolkit exercises and Assignment I use COBIT 2019.`r`rSpecify the version in audit criteria." 66 186 396 276 22)
 [void](Add-Text $s 'Panel heading explore' 'Explore the new framework' 498 124 396 40 24 $true)
 [void](Add-Text $s 'Access' "Basic Access is free for members and nonmembers.`r`rPremium Access adds the Design Guide and assessment resources.`r`rA separate workbook supports offline reference." 498 186 396 260 22)
 Add-Source $s 'Sources: ISACA, COBIT 7 framework and refreshed-framework FAQ (accessed 6 December 2026)' $framework
 Add-Note $s 'Return to the COBIT 2019 core model on the next slide. Existing exercises remain tied to that version. Students may compare the versions without treating the old workbook as an official COBIT 7 toolkit.' @($framework,$faq)

 if($deck.Slides.Count -ne 69){throw 'Incorrect resulting slide count.'}
 $deck.SaveAs($candidate,24)
 # Render every slide and measure only authored text. Do not reformat pre-existing slides.
 $issues=@()
 for($i=1;$i -le 69;$i++){
  $s=$deck.Slides.Item($i)
  $s.Export((Join-Path $render ('slide-{0:d2}.png' -f $i)),'PNG',1280,720)
  if($i -ge 22 -and $i -le 28){
   foreach($sh in $s.Shapes){
    if($sh.HasTextFrame -and $sh.TextFrame.HasText){
     $bound=$sh.TextFrame.TextRange.BoundTop+$sh.TextFrame.TextRange.BoundHeight
     if($bound -gt ($sh.Top+$sh.Height+2)){$issues+=@{slide=$i;shape=$sh.Name;bottom=$bound;boxBottom=$sh.Top+$sh.Height}}
    }
   }
  }
 }
 ConvertTo-Json -InputObject @($issues) -Depth 4 | Set-Content (Join-Path $work 'text-overflows.json') -Encoding UTF8
 Write-Output ('Created '+$deck.Slides.Count+' slides; inserted slides 21–28. Text overflow warnings: '+$issues.Count)
} finally {if($deck){$deck.Close()};if(!$alreadyRunning){$app.Quit()};[void][Runtime.InteropServices.Marshal]::ReleaseComObject($app)}
