# Prepares the Flutter web build (from the web-demo branch) for publishing as a page:
# Arabic RTL, title, loading message. Usage: python3 tool/prepare_web_demo.py <build/web folder>
# Then leave out the files the page host does not serve: assets/AssetManifest.bin, assets/NOTICES,
# assets/shaders/ (Android-only effects), *.symbols and *.map (debugging only).
import re, json, sys
d=sys.argv[1]
p=d+'/index.html'
s=open(p,encoding='utf-8').read()
s=re.sub(r'<!--.*?-->','',s,flags=re.S)
s=s.replace('<html>','<html lang="ar" dir="rtl">')
s=s.replace('<meta name="description" content="A new Flutter project.">','<meta name="description" content="منصة الرعاية الصحية المتكاملة: نسخة تجريبية ببيانات وهمية">\n  <meta name="viewport" content="width=device-width, initial-scale=1.0">\n  <meta name="theme-color" content="#0E7C86">')
s=s.replace('content="medical_app"','content="الرعاية الصحية"')
s=s.replace('<title>medical_app</title>','<title>منصة الرعاية الصحية (تجريبي)</title>\n  <meta name="claude:search" content="نسخة تجريبية من منصة طبية عربية تعمل في المتصفح، بحسابات جاهزة للمريض والطبيب والصيدلية والمعمل ومركز الأشعة. المريض يحجز ويرى روشتاته ونتائجه، والطبيب يكتب الروشتة ويطلب الفحوص، والصيدلية تصرف، والمعمل يرسل النتائج. ألوان طبية هادئة، وكل البيانات وهمية.">')
s=s.replace('<body>','''<body style="margin:0;background:#F6F9F9">
  <div id="loading" style="position:fixed;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;font-family:system-ui,sans-serif;color:#0E7C86;gap:14px">
    <div style="width:44px;height:44px;border:4px solid #cfe5e7;border-top-color:#0E7C86;border-radius:50%;animation:spin 1s linear infinite"></div>
    <div style="font-size:17px">جاري تحميل التطبيق…</div>
    <div style="font-size:13px;color:#5b6b6c">أول مرة قد تأخذ دقيقة على إنترنت بطيء</div>
  </div>
  <style>@keyframes spin{to{transform:rotate(360deg)}}</style>
  <script>window.addEventListener('flutter-first-frame',function(){var l=document.getElementById('loading');if(l)l.remove();});</script>''')
open(p,'w',encoding='utf-8').write(s)
m=json.load(open(d+'/manifest.json',encoding='utf-8'))
m.update(name='منصة الرعاية الصحية (تجريبي)',short_name='الرعاية الصحية',description='نسخة تجريبية ببيانات وهمية',lang='ar',dir='rtl',background_color='#F6F9F9',theme_color='#0E7C86')
json.dump(m,open(d+'/manifest.json','w',encoding='utf-8'),ensure_ascii=False,indent=2)
