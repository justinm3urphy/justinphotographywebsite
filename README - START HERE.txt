===============================================================
 JUSTIN TANG PHOTOGRAPHY  -  cogroup.studio
 How to run your website. Last updated 19 Sep 2026.
===============================================================

There are only THREE things you will ever do:

   A. Change some wording        -> edit content.txt
   B. Add or remove photos       -> drag files into images\
   C. Publish it                 -> UPDATE WEBSITE.bat, then push

To look at the site before publishing, double-click PREVIEW.bat and it
opens in your browser at http://localhost:8080. (Opening index.html
directly from the folder also works, but the browser then refuses the
site's font and a couple of small things, so it looks slightly off.)

Everything else is automatic.


===============================================================
 FOLDER LAYOUT
===============================================================

   Website\
   |
   |-- UPDATE WEBSITE.bat     <<< RUN THIS after any change
   |-- PREVIEW.bat            <<< look at the site locally
   |-- content.txt            <<< EDIT THIS to change wording
   |-- README - START HERE.txt    (this file)
   |
   |-- images\                <<< PUT PHOTOS HERE
   |     |-- projects\<name>\4x5\      your project photos
   |     |-- gallery\4x5\              standalone gallery photos
   |     |-- main_page\background\     homepage hero photos
   |     \-- ...\thumbs\               AUTO-MADE. Never touch.
   |
   |-- _scripts\              <<< IGNORE THIS FOLDER ENTIRELY
   |                              (the machinery. Don't open it.)
   |-- fonts\                    the site's typeface (Inter), self-hosted
   |-- _config.yml               tells GitHub Pages not to publish the
   |                              READMEs, content.txt and the .bat files
   |
   \-- the .html / .css / .js files
                              <<< DON'T EDIT THESE BY HAND
                                  They get rebuilt automatically.
                                  They must stay in this top folder
                                  or GitHub Pages won't find them.

Rule of thumb: you touch content.txt, images\, and the .bat.
Nothing else.


===============================================================
 A. CHANGING WORDING
===============================================================

1. Open  content.txt  (double-click, opens in Notepad)
2. Change the text UNDER any [heading]
3. Save
4. Double-click  UPDATE WEBSITE.bat

Rules:
  - NEVER change the [heading] lines. They tell the script where
    the text belongs.
  - Lines starting with # are notes, ignored.
  - Keep each piece of text on ONE line.
  - To write an & symbol, just type &

If you typo a [heading], the script tells you which one didn't
match. It won't fail silently.


===============================================================
 B. ADDING AND REMOVING PHOTOS
===============================================================

TO ADD PHOTOS
  1. Drop them into the right folder:

       images\projects\<project name>\4x5\    (or 5x4 / 16x9)
       images\gallery\4x5\                    (or 5x4 / 16x9)

     Export at whatever size you like from Lightroom. The
     updater shrinks anything bigger than 2000px on the long
     edge automatically, before it ever reaches the website.
     Never put anything in a "thumbs" folder.

  2. Double-click  UPDATE WEBSITE.bat

TO REMOVE PHOTOS
  1. Delete the photo from the folder (normal Windows delete)
  2. Double-click  UPDATE WEBSITE.bat

     It removes the leftover thumbnail and takes the photo off
     every page automatically.

GALLERY PAGE
  images\gallery\ is hand-picked single frames only - project photos are
  NOT pulled in automatically any more. It is sorted by filename, so
  a number prefix (01-, 02-, ...) sets the order on the page.

TO CHOOSE WHICH PHOTOS CAN BE A PROJECT'S COVER
  The tiles on the home page and the projects page show a different
  photo from that project every time someone loads the page. By
  default any photo in 4x5 can come up. To limit it to your best:

  1. Make the folder:   images\projects\<project name>\cover\
  2. Copy 3-6 favourites into it (copies - the originals stay put)
  3. Double-click  UPDATE WEBSITE.bat

     Only the photos in cover\ will be used from then on. Delete the
     folder to go back to using everything.

TO ADD YOUR GEAR PHOTOS  (the "what i shoot with" section on meet me)
  Photograph each item on black, then save the files with these
  exact names:

       images\gear\sigma-24-70.jpg
       images\gear\sony-70-200.jpg
       images\gear\sony-200-600.jpg
       images\gear\sony-a1.jpg

  Double-click UPDATE WEBSITE.bat. Items with a photo appear; items
  without one stay hidden. With no photos at all the whole section
  is hidden, so nothing is broken in the meantime. Export size does
  not matter - the updater shrinks them. The wording is in
  content.txt under [gear.*].

TO ADD A WHOLE NEW PROJECT
  1. Make the folder:   images\projects\<new name>\4x5\
  2. Copy any existing project-*.html, rename it to
     project-<new name>.html, and change the title inside
  3. Run UPDATE WEBSITE.bat

     If you forget step 2, the script tells you exactly which
     folder has no page yet.

TO GROUP AN ALBUM INTO SHOOTS  (Lotus Cup, Lauv, ...)
  Open  shoots.txt.  One block per shoot: which album, title,
  date, your write-up (text =) and the photo file names in the
  order to show them. The instructions are at the top of the file.
  A blank date or write-up is simply left off the page. Photos no
  shoot lists appear under "More". Save, run UPDATE WEBSITE.bat.

  Don't hand-edit the photo area of a project-*.html page: the
  build rewrites everything between the SHOOTS:START and
  SHOOTS:END comments.

TO CAPTION PHOTOS  (the line under a photo in the viewer)
  Open  captions.txt  (double-click, opens in Notepad). Every photo on
  the site is listed, one per line:

       images/projects/f1/4x5/DSC00901.jpg | Marina Bay, Saturday night | 1/30s f/4 200mm

  Type a caption after the first |. The caption also becomes the
  photo's alt text, which is what Google Images reads - so "Lotus
  Emira, Sentosa" is worth far more than nothing. Leave the path
  alone. Run UPDATE WEBSITE.bat; new photos are added to the list
  for you each time it runs.

  The camera settings (third column) are filled in FOR YOU: step 5 of
  the updater finds each photo in F:\Lightroom Export and
  H:\My Drive\Lightroom Export (same filename, then a pixel check so a
  reused Sony number can't pick the wrong frame) and copies the
  shutter / aperture / focal length out of the export. It only fills
  empty cells, so anything you type stays. A fourth column holds the
  date and lens as a memory jog while you caption; the site ignores
  it. _scripts\caption-hints.txt (not published) also says which
  export folder each frame came from. Photos it can't find - older
  exports, different crops - just stay blank; type them if you care.

  The viewer always shows "album . 07 / 43" under the photo even
  without captions.

THE "TRUSTED BY" ROWS  (home page)
  Each client is a row: logo, name, a one-line note, and a photo from
  the shoot that appears when the mouse is over the row. Names and
  notes are in content.txt under [clients.*]; a blank note shows the
  name only. Logos live in images\main_page\clients\<name>.png.
  To add the photo to a row, open index.html, find the row, and copy
  the <span class="client-frame"> from the Lotus row, pointing it at a
  thumbnail (a path with \thumbs\ in it). Rows with a photo are links
  to the album; rows without are plain.

THE ALBUM LIST UNDER YOUR NAME  (home page)
  Built from the project folders, so a new project appears by itself.
  On a computer, hovering an album swaps the big photo behind your
  name for one of that album's covers (from the cover\ folder).

THE "ENQUIRE" BOX AT THE END OF EVERY ALBUM
  Wording is in content.txt under [site.cta_lead] and [site.cta_button].
  The "Next: ..." button cycles through the albums automatically.

GALLERY: INDEX OR LIGHT TABLE
  On a computer the gallery has a switch above the photos. "Light
  table" scatters the same photos like prints on a table; drag them
  about with the mouse, click one to open it. Phones only get the
  index. Nothing to maintain - it uses the same photos.


===============================================================
 C. PUBLISHING TO GITHUB  (making it go live)
===============================================================

Your site is at https://cogroup.studio and lives in the GitHub
repo:  justinm3urphy/justinphotographywebsite

STEP 1 - Run the updater
     Double-click  UPDATE WEBSITE.bat
     Wait for "DONE." and check nothing is listed as a PROBLEM.

STEP 2 - Look at it yourself
     Double-click PREVIEW.bat. Check the home page and the gallery,
     click a photo to check the viewer works, swipe on your phone if
     you can. ALWAYS do this. The site is live - mistakes go public.

STEP 3 - Push it

     Open a terminal IN THIS FOLDER. Easiest way:
     click the address bar in File Explorer, type  cmd  , Enter.

     Then run these three, one at a time:

         git add .
         git commit -m "Added new automotive photos"
         git push

     What they do:
         git add .        gathers up everything you changed
         git commit -m    saves it with a note describing it
         git push         uploads it to GitHub

     Change the message in quotes to whatever you did.

STEP 4 - Wait about 60 seconds
     GitHub rebuilds the site automatically. Then open
     https://cogroup.studio and confirm your change is live.
     If you don't see it, hard-refresh with Ctrl+F5.


THINGS THAT WILL COME UP
------------------------

"git is not recognized"
     Git isn't installed on that machine. Get it from
     https://git-scm.com/download/win  - accept all defaults.
     Or use GitHub Desktop (https://desktop.github.com) which
     gives you buttons instead of commands: it shows your changed
     files, you type a message, click "Commit", then "Push".

It asks who I am (first time only)
         git config --global user.name "Justin Tang"
         git config --global user.email "justintangapple@gmail.com"

It lists a LOT of changed files
     Expected the first time - the thumbnails alone are 214 new
     files, plus every page was rebuilt. That's normal.

"failed to push / rejected"
     Someone (or another machine) changed the repo since you last
     pulled. Run  git pull  first, then push again.

I want to see what changed before committing
         git status          lists changed files
         git diff            shows the actual changes


===============================================================
 PHOTO SIZES  (why you can export big from Lightroom)
===============================================================

You do not need to think about export size any more.

UPDATE WEBSITE.bat now shrinks photos for you, in this order:

  1. Any photo over 2000px on the long edge is resized down to
     2000px and saved at quality 85.
  2. Anything still over 1MB is re-encoded.
  3. Everything else is left completely alone.
  4. Then thumbnails are made from the result: 600px for the grids,
     1000px for the cover\ and banner\ photos that fill the big tiles.

So a 6000px, 3MB Lightroom export becomes about 400KB before it
ever reaches the site. Tested: 3,248 KB -> 387 KB.

TWO THINGS WORTH KNOWING

  - It edits the photo in the images\ folder IN PLACE. Your
    Lightroom catalogue is the master copy - the website folder
    is not a backup, and never was.

  - Each photo is processed ONCE. A record is kept in
    _scripts\.optimized.json so the same photo is never
    re-compressed twice. That matters: every JPEG re-encode
    loses a little quality, and doing it on every build would
    slowly degrade your whole library.

Photos already on the site are untouched - they are all within
the limits already.

===============================================================
 MOBILE
===============================================================

The site was already built responsive - 6 screen-size
breakpoints, a bottom nav bar on phones, iPhone notch handling.
That part was done well.

The thumbnails matter most on mobile. Browsing your gallery on a
phone used to download 122 MB. It now downloads 8.6 MB, with no
visible quality loss - the grid photos are only ~110px wide on a
phone, and the thumbnails are 600px.

UPDATE WEBSITE.bat checks the mobile essentials every run:
  - every page has a viewport tag (without it, phones show the
    desktop layout shrunk to unreadable)
  - every page loads styles.css and has the bottom nav
  - the bottom nav is identical on all pages
  - all grid photos use thumbnails
  - every image link points at a file that exists

Still open it on your actual phone before pushing. A script can
check structure; it can't tell you if something looks wrong.


===============================================================
 WHAT WAS WRONG BEFORE (all fixed)
===============================================================

1. sync-website.ps1 COULD NOT RUN AT ALL.
   Four PowerShell syntax errors - it failed instantly, every
   time. So any photos you added were never picked up. Rewritten.

2. THE PROJECT LIST WAS HARDCODED.
   A new project folder would have been silently ignored. It now
   detects folders automatically and warns about missing pages.

3. DEAD HERO CODE.
   The sync script looked for an image path that doesn't exist,
   so it did nothing. It now picks a hero photo at build time.

4. FOOTER INCONSISTENCIES.
   projects.html had lowercase "built with google antigravity"
   and was missing the social links the other 9 pages had.

5. THE MOBILE NAV BAR DIDN'T MATCH BETWEEN PAGES.
   "meet me" had an icon on one page only, so the bar changed as
   you navigated on a phone.

6. GRIDS LOADED FULL-SIZE PHOTOS.
   gallery.html made a visitor download 122 MB. Now 8.6 MB.
   Your original photos were never modified - clicking a photo
   still opens the full-resolution file.

7. Optimize-Images.ps1 DID NOTHING (now rewritten).
   The old one only acted on files over 1 MB AND wider than
   2000px, so it skipped every photo while reporting success.
   It has been replaced with a working version that runs as
   part of the updater - see PHOTO SIZES below.


===============================================================
 IF SOMETHING GOES WRONG
===============================================================

Every version of every file is in git, so nothing is ever lost:
GitHub Desktop's History tab shows each change and can restore it.

If you already pushed something bad, you can undo the last
commit with:

    git revert HEAD
    git push

That publishes an "undo" rather than erasing history, which is
the safe option.


===============================================================
 MOVING THIS FOLDER TO ANOTHER PC
===============================================================

Everything uses relative paths. Zip it, move it, unzip anywhere -
it still works. Only needs Windows PowerShell, which every
Windows PC already has. Nothing to install.

Two things:

1. Windows sometimes BLOCKS scripts that came out of a zip.
   If a .bat won't run: right-click it -> Properties ->
   tick "Unblock" -> OK.

2. If the PC you're copying TO has newer work than this copy,
   copying over the top will destroy it. Check first.

===============================================================
