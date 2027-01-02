" Menu Translations: Georgian
" Maintainer: Lev <le1vddd@gmail.com>
" Last Change: 01 Jan 2027
"
"
" Quit when menu translations have already been done.
"
" Check is
"
if exists("did_menu_trans")
   finish
endif
let g:did_menu_trans = 1
let s:keepcpo= &cpo
set cpo&vim

scriptencoding utf-8

" Top
menutrans &File				&ფაილი
menutrans &Edit				&რედაქტირება
menutrans &Tools			&ხელსაწყოები
menutrans &Syntax			&სინტაქსი
menutrans &Buffers			&ბუფერები
menutrans &Window			&ფანჯარა
menutrans &Help				&დახმარება
"
"
"
" Submenu of menu Help
menutrans &Overview<Tab><F1>		&მიმოხილვა<Tab><F1>
menutrans &User\ Manual			მომხმარებლის\ &სახელმძღვანელი
menutrans &How-to\ links		&ინსტრუქციების\ ბმულები
menutrans &Find\.\.\.			&ძიება\.\.\.
"--------------------
menutrans &Credits			&ავტორები
menutrans Co&pying			&ლიცენზია
menutrans &Sponsor		    პროექტის\ &მხარდაჭერა
menutrans O&rphans			&ქველმოქმედება
"--------------------
menutrans &Version			&მიმდინარე\ ვერსია
menutrans &About			პროგრამის\ &შესახებ
"
"
" Submenu of File menu
menutrans &Open\.\.\.<Tab>:e		&გახსნა\.\.\.<Tab>:e
menutrans Sp&lit-Open\.\.\.<Tab>:sp	გახსნა\ &გაყოფილ\ ფანჯარაში\.\.\.<Tab>:sp
menutrans Open\ &Tab\.\.\.<Tab>:tabnew	გახსნა\ ახალ\ &ჩანართში\.\.\.<Tab>:tabnew
menutrans &New<Tab>:enew		&ახალი<Tab>:enew
menutrans &Close<Tab>:close		&დახურვა<Tab>:close
"--------------------
menutrans &Save<Tab>:w			&შენახვა<Tab>:w
menutrans Save\ &As\.\.\.<Tab>:sav	შენახვა\ &როგორც\.\.\.<Tab>:sav
"--------------------
menutrans Split\ &Diff\ with\.\.\.	&შედარება\ გაყოფილ\ ფანჯარაში\.\.\.
menutrans Split\ Patched\ &By\.\.\.	შედარება\ &პატჩის\ გამოყენებით\.\.\.
"--------------------
menutrans &Print			&ბეჭდვა\.\.\.
menutrans Sa&ve-Exit<Tab>:wqa		შენახვა\ და\ &გასვლა<Tab>:wqa
menutrans E&xit<Tab>:qa			&გასვლა<Tab>:qa
"
"
" Submenu of Edit menu
menutrans &Undo<Tab>u			&გაუქმება<Tab>u
menutrans &Redo<Tab>^R			&დაბრუნება<Tab>Ctrl+R
menutrans Rep&eat<Tab>\.		&ხელახლა\ ცდა<Tab>\.
"--------------------
menutrans Cu&t<Tab>"+x			&ამოჭრა<Tab>"+x
menutrans &Copy<Tab>"+y			&კოპირება<Tab>"+y
menutrans &Paste<Tab>"+gP		ჩასმა<Tab>"+g\ Shift+P
menutrans Put\ &Before<Tab>[p		ჩასმა\ &წინ<Tab>[p
menutrans Put\ &After<Tab>]p		ჩასმა\ &შემდეგ<Tab>]p
menutrans &Delete<Tab>x			&წაშლა<Tab>x
menutrans &Select\ All<Tab>ggVG		ყველას\ მონიშვნა<Tab>gg\ Shift+V\ Shift+G
"--------------------
" if has("win32") || has("gui_gtk") || has("gui_kde") || has("gui_motif")
menutrans &Find\.\.\.			&ძიება\.\.\.
menutrans Find\ and\ Rep&lace\.\.\.    ძიება\ და\ ჩა&ნაცვლება\.\.\.
" else
menutrans &Find<Tab>/			&ძიება<Tab>/
menutrans Find\ and\ Rep&lace<Tab>:%s	ძიება\ და\ ჩა&ნაცვლება<Tab>:%s
menutrans Find\ and\ Rep&lace<Tab>:s	ძიება\ და\ ჩა&ნაცვლება<Tab>:s
"--------------------
menutrans Settings\ &Window			პარამეტრების\ &ფანჯარა\.\.\.
menutrans Startup\ &Settings			გაშვების\ &პარამეტრები
menutrans &Global\ Settings			ზოგადი\ პარამეტრები
menutrans F&ile\ Settings			&ფაილის\ პარამეტრები
menutrans Show\ C&olor\ Schemes\ in\ Menu	ფერთა\ &სქემების\ ჩვენება\ მენიუში
menutrans C&olor\ Scheme			ფერთა\ &სქემა
menutrans Show\ &Keymaps\ in\ Menu    &კლავიატურის\ განლაგებების\ ჩვენება\ მენიუში
menutrans &Keymap				&კლავიატურის\ განლაგება
menutrans None					არცერთი
menutrans Select\ Fo&nt\.\.\.			&შრიფტის\ არჩევა\.\.\.
">>>----------------- Edit/Global settings
menutrans Toggle\ Pattern\ &Highlight<Tab>:set\ hls!		დამთხვევების\ &გამოკვეთა<Tab>:set\ hls!
menutrans Toggle\ &Ignoring\ Case<Tab>:set\ ic!			&რეგისტრის\ უგულებელყოფა<Tab>:set\ ic!
menutrans Toggle\ &Showing\ Matched\ Pairs<Tab>:set\ sm!	წყვილი\ &ფრჩხილების\ ჩვენება<Tab>:set\ sm!
menutrans &Context\ lines					&კონტექსტის\ ხაზები
menutrans &Virtual\ Edit    &ვირტუალური\ რედაქტირება
menutrans Toggle\ Insert\ &Mode<Tab>:set\ im!			ჩასმის\ რე&ჟიმი<Tab>:set\ im!
menutrans Toggle\ Vi\ C&ompatibility<Tab>:set\ cp!		Vi-სთან\ &თავსებადობა<Tab>:set\ cp!
menutrans Search\ &Path\.\.\.					&ძიების\ გზა\.\.\.
menutrans Ta&g\ Files\.\.\.					&ტეგების\ ფაილები\.\.\.
"
menutrans Toggle\ &Toolbar                            &ხელსაწყოთა\ პანელი
menutrans Toggle\ &Bottom\ Scrollbar                  &ქვედა\ გადახვევის\ ზოლი
menutrans Toggle\ &Left\ Scrollbar                    &მარცხენა\ გადახვევის\ ზოლი
menutrans Toggle\ &Right\ Scrollbar                   მარ&ჯვენა\ გადახვევის\ ზოლი
">>>->>>------------- Edit/Global settings/Virtual edit
menutrans Never                                       არასდროს
menutrans Block\ Selection                            ბლოკური\ მონიშვნისას
menutrans Insert\ mode                                ჩასმის\ რეჟიმში
menutrans Block\ and\ Insert                          ბლოკური\ მონიშვნისას\ და\ ჩასმის\ რეჟიმში
menutrans Always                                      ყოველთვის

">>>----------------- Edit/File settings


menutrans Toggle\ Line\ &Numbering<Tab>:set\ nu!                ხაზების\ &ნუმერაცია<Tab>:set\ nu!
menutrans Toggle\ relati&ve\ Line\ Numbering<Tab>:set\ rnu!     ხაზების\ &ფარდობითი\ ნუმერაცია<Tab>:set\ rnu!
menutrans Toggle\ &List\ Mode<Tab>:set\ list!                   უხილავი\ &სიმბოლოების\ ჩვენება<Tab>:set\ list!
menutrans Toggle\ Line\ &Wrapping<Tab>:set\ wrap!               ხაზების\ &გადატანა<Tab>:set\ wrap!
menutrans Toggle\ W&rapping\ at\ word<Tab>:set\ lbr!            სიტყვების\ &მიხედვით\ გადატანა<Tab>:set\ lbr!
menutrans Toggle\ Tab\ &Expanding<Tab>:set\ et!                 &ტაბულაციის\ შეცვლა\ გამოტოვებებით<Tab>:set\ et!
menutrans Toggle\ &Auto\ Indenting<Tab>:set\ ai!                &ავტომატური\ შეწევა<Tab>:set\ ai!
menutrans Toggle\ &C-Style\ Indenting<Tab>:set\ cin!            &C-სტილის\ შეწევა<Tab>:set\ cin!


">>>---
menutrans &Shiftwidth                                   &შეწევის\ სიგანე
menutrans Soft\ &Tabstop                                &რბილი\ ტაბულაციის\ სიგანე
menutrans Te&xt\ Width\.\.\.                            &ტექსტის\ სიგანე\.\.\.
menutrans &File\ Format\.\.\.                           &ფაილის\ ფორმატი\.\.\.
"
"
"
" Submenu of Tools menu
menutrans &Jump\ to\ this\ tag<Tab>g^]		ამ\ &ტეგზე\ გადასვლა<Tab>g\ Ctrl+]
menutrans Jump\ &back<Tab>^T			&უკან\ დაბრუნება<Tab>Ctrl+T
menutrans Build\ &Tags\ File			ტეგების\ &ფაილის\ შექმნა
"-------------------
menutrans &Folding				&ჩაკეცვა
menutrans &Spelling				&მართლწერა
menutrans &Diff					&შედარება
"-------------------
menutrans &Make<Tab>:make			&კომპილაცია<Tab>:make
menutrans &List\ Errors<Tab>:cl			&შეცდომების\ სია<Tab>:cl
menutrans L&ist\ Messages<Tab>:cl!		&შეტყობინებების\ სია<Tab>:cl!
menutrans &Next\ Error<Tab>:cn		    შემდეგი\ &შეცდომა<Tab>:cn
menutrans &Previous\ Error<Tab>:cp		&წინა\ შეცდომა<Tab>:cp
menutrans &Older\ List<Tab>:cold		&ძველი\ სია<Tab>:cold
menutrans N&ewer\ List<Tab>:cnew		&ახალი\ სია<Tab>:cnew
menutrans Error\ &Window			შეცდომების\ &ფანჯარა
menutrans Show\ Compiler\ Se&ttings\ in\ Menu	კომპილატორის\ &პარამეტრების\ ჩვენება
menutrans Se&T\ Compiler			კომპილატორის\ ა&რჩევა





"-------------------
menutrans &Convert\ to\ HEX<Tab>:%!xxd           HEX-ში\ &გარდაქმნა<Tab>:%!xxd
menutrans Conve&rt\ back<Tab>:%!xxd\ -r         &უკან\ გარდაქმნა<Tab>:%!xxd\ -r

">>>---------------- Tools/Spelling
menutrans &Spell\ Check\ On                     მართლწერის\ &შემოწმების\ ჩართვა
menutrans Spell\ Check\ &Off                    მართლწერის\ შემოწმების\ &გამორთვა
menutrans To\ &Next\ error<Tab>]s               &შემდეგ\ შეცდომაზე\ გადასვლა<Tab>]s
menutrans To\ &Previous\ error<Tab>[s           &წინა\ შეცდომაზე\ გადასვლა<Tab>[s
menutrans Suggest\ &Corrections<Tab>z=          &შესწორების\ ვარიანტები<Tab>z=
menutrans &Repeat\ correction<Tab>:spellrepall  შესწორების\ &გამეორება<Tab>:spellrepall
"-------------------

menutrans Set\ language\ to\ "en"		ენის\ დაყენება:\ "en"
menutrans Set\ language\ to\ "en_au"		ენის\ დაყენება:\ "en_au"
menutrans Set\ language\ to\ "en_ca"		ენის\ დაყენება:\ "en_ca"
menutrans Set\ language\ to\ "en_gb"		ენის\ დაყენება:\ "en_gb"
menutrans Set\ language\ to\ "en_nz"		ენის\ დაყენება:\ "en_nz"
menutrans Set\ language\ to\ "en_us"		ენის\ დაყენება:\ "en_us"
menutrans &Find\ More\ Languages		სხვა\ &ენების\ მოძებნა
let g:menutrans_set_lang_to =			'ენის  დაყენება:'
">>>---------------- Folds

menutrans &Enable/Disable\ folds<Tab>zi         ჩაკეცვის\ &ჩართვა/გამორთვა<Tab>zi
menutrans &View\ Cursor\ Line<Tab>zv            &კურსორის\ ხაზის\ ჩვენება<Tab>zv
menutrans Vie&w\ Cursor\ Line\ only<Tab>zMzx    &მხოლოდ\ კურსორის\ ხაზის\ ჩვენება<Tab>zMzx
menutrans C&lose\ more\ folds<Tab>zm            მეტი\ &ბლოკის\ ჩაკეცვა<Tab>zm
menutrans &Close\ all\ folds<Tab>zM             &ყველა\ ბლოკის\ ჩაკეცვა<Tab>zM
menutrans &Open\ all\ folds<Tab>zR              ყველა\ ბლოკის\ &გაშლა<Tab>zR
menutrans O&pen\ more\ folds<Tab>zr             მეტი\ ბლოკის\ გა&შლა<Tab>zr
menutrans Fold\ Met&hod                         ჩაკეცვის\ მე&თოდი
menutrans Create\ &Fold<Tab>zf                  ჩაკეცვის\ &შექმნა<Tab>zf
menutrans &Delete\ Fold<Tab>zd                  ჩაკეცვის\ წა&შლა<Tab>zd
menutrans Delete\ &All\ Folds<Tab>zD            ყველა\ ჩაკეცვის\ &წაშლა<Tab>zD
menutrans Fold\ col&umn\ width                  ჩაკეცვის\ ს&ვეტის\ სიგანე

">>>->>>----------- Tools/Folds/Fold Method



menutrans M&anual				ხელით\ მართვა
menutrans I&ndent				&შეწევების\ მიხედვით
menutrans E&xpression			&გამოსახულების\ მიხედვით
menutrans S&yntax				&სინტაქსის\ მიხედვით
menutrans &Diff					&განსხვავებების\ მიხედვით
menutrans Ma&rker			&მარკერების\ მიხედვით
">>>--------------- Sub of Tools/Diff


menutrans &Update				&განახლება
menutrans &Get\ Block				ბლოკის\ &მიღება
menutrans &Put\ Block				ბლოკის\ &გადატანა
">>>--------------- Tools/Error window



menutrans &Update<Tab>:cwin			&განახლება<Tab>:cwin
menutrans &Close<Tab>:cclose    &დახურვა<Tab>:cclose
menutrans &Open<Tab>:copen      &გახსნა<Tab>:copen
"
"
" Syntax menu
"
menutrans &Show\ File\ Types\ in\ menu      ფაილის\ &ტიპების\ ჩვენება\ მენიუში
menutrans Set\ '&syntax'\ only              მხოლოდ\ '&syntax'-ის\ დაყენება
menutrans Set\ '&filetype'\ too             '&filetype'-ის\ დაყენებაც
menutrans &Off                              &გამორთვა
menutrans &Manual                           &ხელით\ მართვა
menutrans A&utomatic                        &ავტომატური
menutrans on/off\ for\ &This\ file          ჩართვა/გამორთვა\ &ამ\ ფაილისთვის
menutrans Co&lor\ test                      &ფერების\ შემოწმება
menutrans &Highlight\ test                  გამოკ&ვეთის\ შემოწმება
menutrans &Convert\ to\ HTML                HTML-ში\ &გარდაქმნა
"

"
" Buffers menu
"
menutrans &Refresh\ menu			მენიუს\ &განახლება
menutrans &Delete				&წაშლა
menutrans &Alternate				&მონაცვლე\ ბუფერი
menutrans &Next					&შემდეგი
menutrans &Previous				&წინა
"
"
" Submenu of Window menu
"
menutrans &New<Tab>^Wn				&ახალი<Tab>Ctrl+W\ n
menutrans S&plit<Tab>^Ws			&გაყოფა<Tab>Ctrl+W\ s
menutrans Split\ &Vertically<Tab>^Wv		&ვერტიკალურად\ გაყოფა<Tab>Ctrl+W\ v
menutrans Sp&lit\ To\ #<Tab>^W^^		გაყოფა\ &მონაცვლე\ ფაილით<Tab>Ctrl+W\ Ctrl+^
menutrans Split\ File\ E&xplorer		&ფაილების\ მმართველი\ გაყოფილ\ ფანჯარაში
"
menutrans &Close<Tab>^Wc			&დახურვა<Tab>Ctrl+W\ c
menutrans Close\ &Other(s)<Tab>^Wo		სხვა\ ფანჯრების\ &დახურვა<Tab>Ctrl+W\ o
"
menutrans Move\ &To				&გადატანა
menutrans Rotate\ &Up<Tab>^WR			გადაადგილება\ &ზემოთ<Tab>Ctrl+W\ Shift+R
menutrans Rotate\ &Down<Tab>^Wr			გადაადგილება\ &ქვემოთ<Tab>Ctrl+W\ r
"
menutrans &Equal\ Size<Tab>^W=			&თანაბარი\ ზომა<Tab>Ctrl+W\ =
menutrans &Max\ Height<Tab>^W_          უდიდესი\ &სიმაღლე<Tab>^W_
menutrans M&in\ Height<Tab>^W1_         უმცირესი\ ს&იმაღლე<Tab>^W1_
menutrans Max\ &Width<Tab>^W\|          უდიდესი\ სი&განე<Tab>^W\|
menutrans Min\ Widt&h<Tab>^W1\|         უმცირესი\ სიგა&ნე<Tab>^W1\|

">>>----------------- Submenu of Window/Move To
menutrans &Top<Tab>^WK				&ზემოთ<Tab>Ctrl+W\ Shift+K
menutrans &Bottom<Tab>^WJ			&ქვემოთ<Tab>Ctrl+W\ Shift+J
menutrans &Left\ side<Tab>^WH		&მარცხნივ<Tab>Ctrl+W\ Shift+H
menutrans &Right\ side<Tab>^WL		&მარჯვნივ<Tab>Ctrl+W\ Shift+L
"
"
" The popup menu
"
menutrans &Undo                     &გაუქმება
menutrans Cu&t                      &ამოჭრა
menutrans &Copy                     &კოპირება
menutrans &Paste                    &ჩასმა
menutrans &Delete                   &წაშლა
menutrans Select\ Blockwise         ბლოკური\ მონიშვნა
menutrans Select\ &Word             &სიტყვის\ მონიშვნა
menutrans Select\ &Line             &ხაზის\ მონიშვნა
menutrans Select\ &Block            &ბლოკის\ მონიშვნა
menutrans Select\ &All              &ყველას\ მონიშვნა
menutrans Select\ &Sentence         წი&ნადადების\ მონიშვნა
menutrans Select\ Pa&ragraph        ა&ბზაცის\ მონიშვნა

" The Spelling popup menu
"
let g:menutrans_spell_change_ARG_to =       'შეიცვალოს\ „%s“-ით'
let g:menutrans_spell_add_ARG_to_word_list = '„%s“-ის\ ლექსიკონში\ დამატება'
let g:menutrans_spell_ignore_ARG =          '„%s“-ის\ გამოტოვება'
"
" The GUI toolbar
"
if has("toolbar")
  if exists("*Do_toolbar_tmenu")
    delfun Do_toolbar_tmenu
  endif
  def g:Do_toolbar_tmenu()
    tmenu ToolBar.New				დოკუმენტის შექმნა
    tmenu ToolBar.Open				დოკუმენტის გახსნა
    tmenu ToolBar.Save				ფაილის შენახვა
    tmenu ToolBar.SaveAll			ყველა ფაილის შენახვა
    tmenu ToolBar.Print				ბეჭდვა
    tmenu ToolBar.Undo				გაუქმება
    tmenu ToolBar.Redo				დაბრუნება
    tmenu ToolBar.Cut				ამოჭრა
    tmenu ToolBar.Copy				კოპირება
    tmenu ToolBar.Paste			    ჩასმა
    tmenu ToolBar.Find				ძიება...
    tmenu ToolBar.FindNext			შემდეგის პოვნა
    tmenu ToolBar.FindPrev			წინას პოვნა
    tmenu ToolBar.Replace			ჩანაცვლება...
    tmenu ToolBar.NewSesn			ახალი სესიის შექმნა
    tmenu ToolBar.LoadSesn			სესიის ჩატვირთვა
    tmenu ToolBar.SaveSesn			სესიის შენახვა
    tmenu ToolBar.RunScript			Vim-ის სკრიპტის გაშვება
    tmenu ToolBar.Shell				ბრძანებათა გარემო (Shell)
    tmenu ToolBar.Make              კომპილაცია
    tmenu ToolBar.RunCtags          ტეგების ფაილის შექმნა
    tmenu ToolBar.TagJump           ტეგზე გადასვლა
    tmenu ToolBar.Help              დახმარება
    tmenu ToolBar.FindHelp          ძიება დოკუმენტაციაში
    tmenu ToolBar.WinClose          მიმდინარე ფანჯრის დახურვა
    tmenu ToolBar.WinMax            მიმდინარე ფანჯრის მაქსიმალური სიმაღლე
    tmenu ToolBar.WinMin            მიმდინარე ფანჯრის მინიმალური სიმაღლე
    tmenu ToolBar.WinSplit          ფანჯრის ჰორიზონტალურად გაყოფა
    tmenu ToolBar.WinVSplit         ფანჯრის ვერტიკალურად გაყოფა
    tmenu ToolBar.WinMaxWidth       მიმდინარე ფანჯრის მაქსიმალური სიგანე
    tmenu ToolBar.WinMinWidth       მიმდინარე ფანჯრის მინიმალური სიგანე
enddef

endif
"
"
" Dialog texts
"
" Find in help dialog
"
let g:menutrans_help_dialog = "აკრიფეთ ბრძანება ან სიტყვა, რომლის პოვნაც გსურთ დოკუმენტაციაში.\n\nჩასმის რეჟიმის ბრძანებების საპოვნელად გამოიყენეთ თავსართი i_ (მაგალითად, i_CTRL-X)\nბრძანებათა სტრიქონის ბრძანებების საპოვნელად გამოიყენეთ თავსართი c_ (მაგალითად, c_<Del>)\nპარამეტრების შესახებ ინფორმაციის საპოვნელად გამოიყენეთ სიმბოლო ' (მაგალითად, 'shiftwidth')"
"
" Search path dialog
"
let g:menutrans_path_dialog = "მძიმით გამოყოფილად მიუთითეთ იმ საქაღალდეების სახელები, რომლებშიც შესრულდება ფაილების ძიება"
"
" Tag files dialog
"
let g:menutrans_tags_dialog = "მძიმით გამოყოფილად მიუთითეთ ტეგების ფაილების სახელები"
"
" Text width dialog
"
let g:menutrans_textwidth_dialog = "მიუთითეთ სიმბოლოების რაოდენობა ტექსტის სიგანის დასაყენებლად\nფორმატირების გასაუქმებლად მიუთითეთ 0"
"

" File format dialog
"
let g:menutrans_fileformat_dialog = "აირჩიეთ ფაილის ფორმატი"
let g:menutrans_fileformat_choices = "&1. Unix\n&2. Dos\n&3. Mac\nგაუქმება (&C)"
let menutrans_no_file = "[სახელის გარეშე]"

let &cpo = s:keepcpo
unlet s:keepcpo
