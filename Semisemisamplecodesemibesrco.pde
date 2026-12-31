// ============================================================================
//  868 - MAHARAJA POLYTECHNIC COLLEGE, S V MANGALAM
//  E-GOVERNANCE CIRCULAR (NOV 2026 - MAR 2027)
//  17-STUDENT REGISTER BOOK + 8-PERIOD ATTENDANCE TRACKER (P = BLUE, A = RED)
//  Platform : APDE (Android Processing Development Environment) / Processing 3-4
//  Mode     : Android Mode (single-file .pde sketch, no external libraries)
//  Data     : II, IV & VI Semester | 80 Working Days | 8 Periods/Day | 640 Hrs
//  Colors   : Present 'P' = Ink Blue (#00308F) | Absent 'A' = Red (#FF0000)
//  Logic    : Starts ALL PRESENT (100% P). Absent 'A' is always FULL 8 PERIODS.
//             Tap any WEEK row/WorkHrs -> Week Register Peek Page.
//             Tap any MONTH footer/header -> Month Register Peek Page.
//             Assign up to 30 absent days/month (active days only) + 0-30 slider.
//             Asks "START EDITING?" confirmation before any tweak.
// ============================================================================

final int HOURS_PER_DAY   = 8;
final int PERIODS_PER_DAY = 8;
final int NUM_STUDENTS    = 17;
final int MAX_MONTH_A_CAP = 30; // Slider cursor range up to 30 days

// Attendance color constants
final int COL_PRESENT_BLUE = 0xFF00308F; // Ink Blue (#00308F)
final int COL_ABSENT_RED   = 0xFFFF0000; // Vibrant Red (#FF0000)

// Cell type constants
final int TYPE_WORK     = 0;
final int TYPE_WORK_SAT = 1;
final int TYPE_HOLIDAY  = 2;
final int TYPE_LEAVE    = 3;

final String[] DAY_NAMES = {
  "MONDAY", "TUESDAY", "WEDNESDAY", "THURSDAY", "FRIDAY", "SATURDAY"
};

final String[] SPEED_LABELS = { "0.5x", "1x", "2x", "4x", "MAX" };
final int[] WORK_DELAYS     = { 480, 220, 110, 50, 16 };
final int[] SKIP_DELAYS     = { 220, 95,  50,  24, 8  };

// ---------------- Data Structures ----------------
class DayCell {
  String label;
  int type;
  int monthDayNum;     // 1..N within spell (0 for holiday/leave)
  int cumDayNum;       // 1..80 overall (0 for holiday/leave)
  int spellIdx;
  int rowIdx;
  boolean visited;
  boolean tallied;
  boolean scanning;

  // Screen coordinates for hit-testing (page-local coords)
  float x, y, w, h;

  DayCell(String label, int type) {
    this.label = label;
    this.type = type;
    this.monthDayNum = 0;
    this.cumDayNum = 0;
    this.spellIdx = 0;
    this.rowIdx = 0;
    this.visited = false;
    this.tallied = false;
    this.scanning = false;
  }
}

class WeekRow {
  DayCell[] cells;
  int expectedDays;
  int expectedHrs;
  int countedDays;
  int countedHrs;
  boolean done;
  float y, h;

  // Work Hrs cell hit-test bounds (page-local)
  float hrX, hrY, hrW, hrH;

  WeekRow(DayCell[] cells) {
    this.cells = cells;
    this.expectedDays = 0;
    this.expectedHrs = 0;
    this.countedDays = 0;
    this.countedHrs = 0;
    this.done = false;
  }
}

class Spell {
  String heading;
  String shortName;
  WeekRow[] rows;

  int refMonthDays;
  int refMonthHrs;
  int refCumDays;
  int refCumHrs;

  int expectedDays;
  int expectedHrs;
  int expectedCumDays;
  int expectedCumHrs;

  int countedDays;
  int countedHrs;
  int cumDaysLive;
  int cumHrsLive;
  boolean done;

  // Layout coordinates (page-local)
  float sectionY, tableY, tableH;
  float footY1, footY2;

  Spell(String heading, String shortName, WeekRow[] rows,
        int refMonthDays, int refMonthHrs, int refCumDays, int refCumHrs) {
    this.heading = heading;
    this.shortName = shortName;
    this.rows = rows;
    this.refMonthDays = refMonthDays;
    this.refMonthHrs = refMonthHrs;
    this.refCumDays = refCumDays;
    this.refCumHrs = refCumHrs;
    this.expectedDays = 0;
    this.expectedHrs = 0;
    this.expectedCumDays = 0;
    this.expectedCumHrs = 0;
    this.countedDays = 0;
    this.countedHrs = 0;
    this.cumDaysLive = 0;
    this.cumHrsLive = 0;
    this.done = false;
  }
}

class TouchButton {
  String label;
  float x, y, w, h;
  boolean active;

  TouchButton(String label) {
    this.label = label;
    this.active = false;
  }

  boolean contains(float px, float py) {
    return px >= x && px <= x + w && py >= y && py <= y + h;
  }
}

class DescToken {
  String word;
  boolean underline;

  DescToken(String word, boolean underline) {
    this.word = word;
    this.underline = underline;
  }
}

// ---------------- Global State ----------------
Spell[] spells;
DescToken[] descTokens;

// Full-day attendance: [student 0..16][cumDayIndex 0..79]
// true = ALL 8 PERIODS PRESENT ('P' Blue #00308F)
// false = ALL 8 PERIODS ABSENT ('A' Red #FF0000)
boolean[][] dayPresent = new boolean[NUM_STUDENTS][80];
String[] studentNames = new String[NUM_STUDENTS];
int activeStudent = 0;

// Cached clickable list of all 80 working DayCells in sequential order
DayCell[] workDaysList = new DayCell[80];
int workDayCount = 0;

int totalExpectedDays     = 0;
int totalExpectedHrs      = 0;
int totalExpectedWeekdays = 0;
int totalExpectedSats     = 0;
int totalExpectedHolidays = 0;
int totalExpectedLeaves   = 0;
int totalGridCells        = 0;

// Live counting state
int curSpell = 0;
int curRow   = 0;
int curCol   = 0;

int countedTotalDays = 0;
int countedTotalHrs  = 0;
int countedWeekdays  = 0;
int countedSats      = 0;
int countedHolidays  = 0;
int countedLeaves    = 0;

boolean isPlaying     = true;
boolean finishingBeat = false;
boolean allDone       = false;
boolean blinkAll      = true;
boolean autoScroll    = true;
int speedMode         = 1;

int lastStepTime = 0;
int nextDelay    = 220;

DayCell lastActiveCell = null;
DayCell selectedCell   = null;
int selectedUntil      = 0;
String statusMsg       = "ALL PRESENT (100% P) • TAP WEEK / MONTH TO PEEK REGISTER";

// ---------------- Edit Gate ("Ask Start Editing Before All Tweak") ----------------
boolean editingUnlocked = false;
boolean showConfirmEditModal = false;
int pendingActionType = 0; // 1=month slider modal, 2=toggle day, 3=week peek edit, 4=month peek edit
int pendingSpellIdx   = 0;
int pendingRowIdx     = 0;
DayCell pendingDayCell = null;
TouchButton confirmStartBtn, confirmCancelBtn;

// ---------------- Register Peek Pages (Week Peek & Month Peek) ----------------
boolean showPeekModal = false;
int peekMode = 0; // 1 = WEEK REGISTER PEEK, 2 = MONTH REGISTER PEEK
int peekSpellIdx = 0;
int peekRowIdx   = 0;
float peekPanelX, peekPanelY, peekPanelW, peekPanelH;
float peekBodyY, peekBodyH;
float peekScrollY = 0;
float peekMaxScroll = 0;
int selectedPeekStudent = 0;

TouchButton pPrevBtn, pNextBtn, pSwitchModeBtn, pAllPBtn, pAllABtn, pSliderBtn, pClosePeekBtn;
TouchButton[] pWeekJumpBtns = new TouchButton[6];

// ---------------- Monthly Absent (A) Editor Modal (Up to 30 Days Cursor) ----------------
boolean showMonthModal = false;
int modalSpellIdx = 0;
int monthAbsentCursor = 0; // 0..30 slider value (clamped to active days in month)
boolean draggingSlider = false;
float sliderX, sliderY, sliderW, sliderH;
TouchButton mMinusBtn, mPlusBtn, mAllPBtn, mAllABtn, mPrevMonthBtn, mNextMonthBtn, mApplyBtn, mCloseBtn;

// ---------------- Weekly Absent (A) Editor Modal (Legacy Quick Modal) ----------------
boolean showWeekModal = false;
int modalWeekSpellIdx = 0;
int modalWeekRowIdx   = 0;
TouchButton wAllPBtn, wAllABtn, wCloseBtn;
TouchButton[] wDayToggleBtns = new TouchButton[6];

// Modal geometry
float modalX, modalY, modalW, modalH;

// Fonts
PFont serifFont = null;
PFont sansFont  = null;

// Layout metrics
float lastW = -1;
float lastH = -1;

float safeTop    = 0;
float safeBottom = 0;
float topBarH    = 0;
float viewportY  = 0;
float viewportH  = 0;

float pageMargin = 0;
float pageX      = 0;
float pageW      = 0;
float padX       = 0;
float padY       = 0;
float tableX     = 0;
float tableW     = 0;
float[] colX     = new float[7];
float[] colW     = new float[7];

float headerBlockH = 0;
float spellTitleH  = 0;
float theadH       = 0;
float dataRowH     = 0;
float footRowH     = 0;
float sectionGap   = 0;
float verifyY      = 0;
float verifyH      = 0;
float semTableY    = 0;
float semTableH    = 0;
float semRowH      = 0;
float contentH     = 0;

// Scrolling & Touch
float scrollY      = 0;
float maxScroll    = 0;
float pressX       = 0;
float pressY       = 0;
float startScrollY = 0;
boolean isDragging = false;
boolean dragMoved  = false;

// Toolbar Buttons (Row 3: 5 tally controls | Row 4: 4 student/edit controls)
TouchButton[] buttons = new TouchButton[9];

// ---------------- Processing Lifecycle ----------------
void settings() {
  fullScreen();
}

void setup() {
  orientation(PORTRAIT); // Android Mode portrait lock
  rectMode(CORNER);
  frameRate(60);

  try {
    serifFont = createFont("Serif", 42, true);
  } catch (Exception e) {
    serifFont = null;
  }
  try {
    sansFont = createFont("SansSerif", 36, true);
  } catch (Exception e) {
    sansFont = null;
  }

  for (int i = 0; i < buttons.length; i++) {
    buttons[i] = new TouchButton("");
  }

  confirmStartBtn  = new TouchButton("START EDITING");
  confirmCancelBtn = new TouchButton("CANCEL");

  pPrevBtn       = new TouchButton("◀ PREV WK");
  pNextBtn       = new TouchButton("NEXT WK ▶");
  pSwitchModeBtn = new TouchButton("MONTH PEEK");
  pAllPBtn       = new TouchButton("ALL P");
  pAllABtn       = new TouchButton("ALL A");
  pSliderBtn     = new TouchButton("0-30 SLIDER");
  pClosePeekBtn  = new TouchButton("CLOSE");
  for (int i = 0; i < 6; i++) {
    pWeekJumpBtns[i] = new TouchButton("");
  }

  mMinusBtn     = new TouchButton("-1 DAY");
  mPlusBtn      = new TouchButton("+1 DAY");
  mAllPBtn      = new TouchButton("ALL P (0 A)");
  mAllABtn      = new TouchButton("ALL A (MAX)");
  mPrevMonthBtn = new TouchButton("< PREV MONTH");
  mNextMonthBtn = new TouchButton("NEXT MONTH >");
  mApplyBtn     = new TouchButton("APPLY TO MONTH");
  mCloseBtn     = new TouchButton("DONE / CLOSE");

  wAllPBtn  = new TouchButton("WEEK ALL P");
  wAllABtn  = new TouchButton("WEEK ALL A");
  wCloseBtn = new TouchButton("DONE / CLOSE");
  for (int i = 0; i < 6; i++) {
    wDayToggleBtns[i] = new TouchButton("");
  }

  initStudentsAllPresent();
  buildDescriptionTokens();
  buildSchedule();
  computeLayout();
  resetCounter(true);
}

void draw() {
  if (width != lastW || height != lastH) {
    computeLayout();
  }

  // Update sequential tally timer
  if (isPlaying && !allDone && !anyModalOpen()) {
    if (millis() - lastStepTime >= nextDelay) {
      lastStepTime = millis();
      advanceOneCell();
    }
  }

  // Clear selected cell outline after 3.5 seconds
  if (selectedCell != null && !anyModalOpen() && millis() > selectedUntil) {
    selectedCell = null;
  }

  // Smooth auto-scroll toward active scanning row
  if (autoScroll && isPlaying && !allDone && !anyModalOpen() && curSpell < spells.length) {
    Spell sp = spells[curSpell];
    int rIdx = constrain(curRow, 0, sp.rows.length - 1);
    float rowCenterY = sp.rows[rIdx].y + sp.rows[rIdx].h * 0.5;
    float desired = constrain(rowCenterY - viewportH * 0.42, 0, maxScroll);
    scrollY = lerp(scrollY, desired, 0.14);
  }
  scrollY = constrain(scrollY, 0, maxScroll);

  float pulse = 0.5 + 0.5 * sin(millis() * 0.0085);
  boolean blinkOn = ((millis() / 320) % 2) == 0;

  background(236, 238, 242);

  // Draw scrollable document inside clipped viewport
  clip(0, (int)viewportY, width, (int)viewportH + 2);
  pushMatrix();
  translate(0, viewportY - scrollY);
  drawDocumentSheet(pulse, blinkOn);
  popMatrix();
  noClip();

  drawScrollbar();
  drawTopBar(pulse, blinkOn);

  // Top-level modals / register peek pages
  if (showMonthModal) {
    drawMonthAbsentModal();
  } else if (showWeekModal) {
    drawWeekAbsentModal();
  } else if (showConfirmEditModal) {
    drawConfirmEditModal();
  } else if (showPeekModal) {
    drawRegisterPeekModal(pulse, blinkOn);
  }
}

boolean anyModalOpen() {
  return showMonthModal || showWeekModal || showConfirmEditModal || showPeekModal;
}

// ---------------- Data Construction ----------------
void initStudentsAllPresent() {
  // Exact 17 student names from the physical register book photos
  String[] actualNames = {
    "AJAY.S",
    "BALAMURUGAN.M",
    "DHINESH",
    "GOPINATH",
    "MANIKANDAN",
    "PERIYASAMY",
    "POOVANDRAN.C",
    "RITHISH.P",
    "SANTHOSH KUMAR.M",
    "SEVUGARAJA.P",
    "SREE SATHISH.P",
    "SUNIL KUMAR",
    "DEEPAK KUMAR",
    "DEEPAK PRIYAN",
    "DEVA",
    "SIVA",
    "RAMKISHORE"
  };
  for (int st = 0; st < NUM_STUDENTS; st++) {
    studentNames[st] = actualNames[st];
    for (int d = 0; d < 80; d++) {
      // ALL PRESENT ('P') FIRST across all 80 active days (8 periods each)
      dayPresent[st][d] = true;
    }
  }
}

int getDayPresentHrs(int st, int cumDayNum) {
  if (cumDayNum < 1 || cumDayNum > 80) return 0;
  return dayPresent[st][cumDayNum - 1] ? PERIODS_PER_DAY : 0;
}

int getDayAbsentHrs(int st, int cumDayNum) {
  if (cumDayNum < 1 || cumDayNum > 80) return 0;
  return dayPresent[st][cumDayNum - 1] ? 0 : PERIODS_PER_DAY;
}

int getWeekPresentHrs(int st, WeekRow rw) {
  int sum = 0;
  for (int c = 0; c < rw.cells.length; c++) {
    DayCell dc = rw.cells[c];
    if (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT) {
      sum += getDayPresentHrs(st, dc.cumDayNum);
    }
  }
  return sum;
}

int getWeekAbsenteesCount(WeekRow rw) {
  int cnt = 0;
  for (int c = 0; c < rw.cells.length; c++) {
    DayCell dc = rw.cells[c];
    if (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT) {
      for (int st = 0; st < NUM_STUDENTS; st++) {
        if (!dayPresent[st][dc.cumDayNum - 1]) cnt++;
      }
    }
  }
  return cnt;
}

// Cumulative expected hours up to week row r in spell s (e.g. 40, 80, 128, 168, 200, 232...)
int getWeekCumExpectedHrs(int sIdx, int rIdx) {
  int sum = 0;
  for (int s = 0; s <= sIdx && s < spells.length; s++) {
    Spell sp = spells[s];
    for (int r = 0; r < sp.rows.length; r++) {
      if (s < sIdx || r <= rIdx) {
        sum += sp.rows[r].expectedHrs;
      }
    }
  }
  return sum;
}

int getWeekCumPresentHrs(int st, int sIdx, int rIdx) {
  int sum = 0;
  for (int s = 0; s <= sIdx && s < spells.length; s++) {
    Spell sp = spells[s];
    for (int r = 0; r < sp.rows.length; r++) {
      if (s < sIdx || r <= rIdx) {
        sum += getWeekPresentHrs(st, sp.rows[r]);
      }
    }
  }
  return sum;
}

int getSpellPresentHrs(int st, Spell sp) {
  int sum = 0;
  for (int r = 0; r < sp.rows.length; r++) {
    sum += getWeekPresentHrs(st, sp.rows[r]);
  }
  return sum;
}

int getSpellAbsentDays(int st, Spell sp) {
  int cnt = 0;
  for (int r = 0; r < sp.rows.length; r++) {
    WeekRow rw = sp.rows[r];
    for (int c = 0; c < rw.cells.length; c++) {
      DayCell dc = rw.cells[c];
      if ((dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT) && !dayPresent[st][dc.cumDayNum - 1]) {
        cnt++;
      }
    }
  }
  return cnt;
}

int getStudentTotalPresentHrs(int st) {
  int sum = 0;
  for (int d = 0; d < 80; d++) {
    if (dayPresent[st][d]) sum += PERIODS_PER_DAY;
  }
  return sum;
}

int getStudentTotalAbsentDays(int st) {
  int cnt = 0;
  for (int d = 0; d < 80; d++) {
    if (!dayPresent[st][d]) cnt++;
  }
  return cnt;
}

// Assign exactly `absentCount` active working days in the given spell as Absent (8 periods)
void applyMonthAbsentDays(int st, int spIdx, int absentCount) {
  Spell sp = spells[spIdx];
  int maxActive = sp.expectedDays;
  int targetA = constrain(absentCount, 0, maxActive);
  int activeSeen = 0;

  for (int r = 0; r < sp.rows.length; r++) {
    WeekRow rw = sp.rows[r];
    for (int c = 0; c < rw.cells.length; c++) {
      DayCell dc = rw.cells[c];
      if (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT) {
        int idx = dc.cumDayNum - 1;
        if (activeSeen < targetA) {
          dayPresent[st][idx] = false; // Full 8 periods ABSENT
        } else {
          dayPresent[st][idx] = true;  // Full 8 periods PRESENT
        }
        activeSeen++;
      }
    }
  }
}

DayCell work(String dt)       { return new DayCell(dt, TYPE_WORK); }
DayCell workSat(String dt)    { return new DayCell(dt, TYPE_WORK_SAT); }
DayCell holiday(String name)  { return new DayCell(name, TYPE_HOLIDAY); }
DayCell leaveCell()           { return new DayCell("----", TYPE_LEAVE); }

void buildDescriptionTokens() {
  String raw = "As per DOTE academic spell details dated 23.11.2026 we have to follow "
             + "the working days as mentioned for II, IV & VI Semester students, "
             + "All days working Hrs = 8 Hrs (Full 8 Periods: P = Blue, A = Red)";
  String[] parts = split(raw, ' ');
  descTokens = new DescToken[parts.length];
  for (int i = 0; i < parts.length; i++) {
    String w = parts[i];
    boolean ul = w.equals("II,") || w.equals("IV") || w.equals("&")
              || w.equals("VI")  || w.equals("Semester");
    descTokens[i] = new DescToken(w, ul);
  }
}

void buildSchedule() {
  // Exact dates from 868 Maharaja Polytechnic College circular image
  WeekRow[] s1Rows = new WeekRow[] {
    new WeekRow(new DayCell[] { work("23.11.2026"), work("24.11.2026"), work("25.11.2026"), work("26.11.2026"), work("27.11.2026"), leaveCell() }),
    new WeekRow(new DayCell[] { work("30.11.2026"), work("01.12.2026"), work("02.12.2026"), work("03.12.2026"), work("04.12.2026"), leaveCell() }),
    new WeekRow(new DayCell[] { work("07.12.2026"), work("08.12.2026"), work("09.12.2026"), work("10.12.2026"), work("11.12.2026"), workSat("12.12.2026") }),
    new WeekRow(new DayCell[] { work("14.12.2026"), work("15.12.2026"), work("16.12.2026"), work("17.12.2026"), work("18.12.2026"), leaveCell() }),
    new WeekRow(new DayCell[] { work("21.12.2026"), work("22.12.2026"), work("23.12.2026"), work("24.12.2026"), holiday("CHRISTMAS"), leaveCell() }),
    new WeekRow(new DayCell[] { work("28.12.2026"), work("29.12.2026"), work("30.12.2026"), work("31.12.2026"), leaveCell(), leaveCell() })
  };

  WeekRow[] s2Rows = new WeekRow[] {
    new WeekRow(new DayCell[] { work("04.01.2027"), work("05.01.2027"), work("06.01.2027"), work("07.01.2027"), work("08.01.2027"), workSat("09.01.2027") }),
    new WeekRow(new DayCell[] { work("11.01.2027"), work("12.01.2027"), work("13.01.2027"), work("14.01.2027"), holiday("PONGAL"), leaveCell() }),
    new WeekRow(new DayCell[] { work("18.01.2027"), work("19.01.2027"), work("20.01.2027"), work("21.01.2027"), holiday("THAIPOOSAM"), leaveCell() }),
    new WeekRow(new DayCell[] { work("25.01.2027"), holiday("REPUBLIC DAY"), work("27.01.2027"), work("28.01.2027"), work("29.01.2027"), workSat("30.01.2027") })
  };

  WeekRow[] s3Rows = new WeekRow[] {
    new WeekRow(new DayCell[] { work("01.02.2027"), work("02.02.2027"), work("03.02.2027"), work("04.02.2027"), work("05.02.2027"), leaveCell() }),
    new WeekRow(new DayCell[] { work("08.02.2027"), work("09.02.2027"), work("10.02.2027"), work("11.02.2027"), work("12.02.2027"), workSat("13.02.2027") }),
    new WeekRow(new DayCell[] { work("15.02.2027"), work("16.02.2027"), work("17.02.2027"), work("18.02.2027"), work("19.02.2027"), leaveCell() }),
    new WeekRow(new DayCell[] { work("22.02.2027"), work("23.02.2027"), work("24.02.2027"), work("25.02.2027"), work("26.02.2027"), workSat("27.02.2027") })
  };

  WeekRow[] s4Rows = new WeekRow[] {
    new WeekRow(new DayCell[] { work("01.03.2027"), work("02.03.2027"), work("03.03.2027"), work("04.03.2027"), work("05.03.2027"), leaveCell() }),
    new WeekRow(new DayCell[] { work("08.03.2027"), work("09.03.2027"), holiday("RAMZAN"), work("11.03.2027"), work("12.03.2027"), workSat("13.03.2027") })
  };

  spells = new Spell[] {
    new Spell("NOVEMBER & DECEMBER 2026 (SPELL-1)", "SPELL-1 (NOV-DEC)", s1Rows, 29, 232, 29, 232),
    new Spell("JANUARY 2027 (SPELL-2)",             "SPELL-2 (JAN)",     s2Rows, 19, 152, 48, 384),
    new Spell("FEBRUARY 2027 (SPELL-3)",            "SPELL-3 (FEB)",     s3Rows, 22, 176, 70, 560),
    new Spell("MARCH 2027 (SPELL-4)",               "SPELL-4 (MAR)",     s4Rows, 10,  80, 80, 640)
  };

  totalExpectedDays     = 0;
  totalExpectedHrs      = 0;
  totalExpectedWeekdays = 0;
  totalExpectedSats     = 0;
  totalExpectedHolidays = 0;
  totalExpectedLeaves   = 0;
  totalGridCells        = 0;
  workDayCount          = 0;

  for (int s = 0; s < spells.length; s++) {
    Spell sp = spells[s];
    int monthCounter = 0;
    for (int r = 0; r < sp.rows.length; r++) {
      WeekRow rw = sp.rows[r];
      int rowDays = 0;
      for (int c = 0; c < rw.cells.length; c++) {
        DayCell dc = rw.cells[c];
        dc.spellIdx = s;
        dc.rowIdx = r;
        totalGridCells++;
        if (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT) {
          rowDays++;
          monthCounter++;
          totalExpectedDays++;
          dc.monthDayNum = monthCounter;
          dc.cumDayNum = totalExpectedDays;
          workDaysList[workDayCount++] = dc;
          if (dc.type == TYPE_WORK) totalExpectedWeekdays++;
          else totalExpectedSats++;
        } else if (dc.type == TYPE_HOLIDAY) {
          totalExpectedHolidays++;
        } else {
          totalExpectedLeaves++;
        }
      }
      rw.expectedDays = rowDays;
      rw.expectedHrs = rowDays * HOURS_PER_DAY;
    }
    sp.expectedDays = monthCounter;
    sp.expectedHrs = monthCounter * HOURS_PER_DAY;
    sp.expectedCumDays = totalExpectedDays;
    sp.expectedCumHrs = totalExpectedDays * HOURS_PER_DAY;
  }
  totalExpectedHrs = totalExpectedDays * HOURS_PER_DAY;
}

// ---------------- Layout Computation ----------------
void computeLayout() {
  lastW = width;
  lastH = height;

  safeTop = max(20, height * 0.030);
  safeBottom = max(18, height * 0.025);

  float barBodyH = max(154, min(232, width * 0.215));
  topBarH = safeTop + barBodyH;
  viewportY = topBarH;
  viewportH = height - topBarH;

  // Row 3: 5 Tally control buttons
  float btnAreaX = width * 0.02;
  float btnAreaW = width * 0.96;
  float btnGap = width * 0.012;
  float btnW5 = (btnAreaW - btnGap * 4) / 5.0;
  float btnH = barBodyH * 0.23;
  float btnY1 = safeTop + barBodyH * 0.45;
  for (int i = 0; i < 5; i++) {
    buttons[i].x = btnAreaX + i * (btnW5 + btnGap);
    buttons[i].y = btnY1;
    buttons[i].w = btnW5;
    buttons[i].h = btnH;
  }

  // Row 4: 4 Student & Edit controls
  float btnW4 = (btnAreaW - btnGap * 3) / 4.0;
  float btnY2 = btnY1 + btnH + barBodyH * 0.05;
  for (int i = 0; i < 4; i++) {
    buttons[5 + i].x = btnAreaX + i * (btnW4 + btnGap);
    buttons[5 + i].y = btnY2;
    buttons[5 + i].w = btnW4;
    buttons[5 + i].h = btnH;
  }

  pageMargin = max(8, width * 0.016);
  pageX = pageMargin;
  pageW = width - pageMargin * 2;
  padX = pageW * 0.022;
  padY = pageW * 0.024;
  tableX = pageX + padX;
  tableW = pageW - padX * 2;

  float dayColW = tableW * 0.146;
  float hrsColW = tableW * 0.124;
  float runX = tableX;
  for (int c = 0; c < 7; c++) {
    colX[c] = runX;
    colW[c] = (c < 6) ? dayColW : hrsColW;
    runX += colW[c];
  }

  headerBlockH = max(106, tableW * 0.155);
  spellTitleH  = max(26, tableW * 0.036);
  theadH       = max(38, tableW * 0.052);
  dataRowH     = max(56, tableW * 0.086);
  footRowH     = max(42, tableW * 0.058);
  sectionGap   = max(18, tableW * 0.028);

  float cursorY = pageMargin + padY + headerBlockH;

  for (int s = 0; s < spells.length; s++) {
    Spell sp = spells[s];
    sp.sectionY = cursorY;
    sp.tableY = cursorY + spellTitleH;

    float ry = sp.tableY + theadH;
    for (int r = 0; r < sp.rows.length; r++) {
      WeekRow rw = sp.rows[r];
      rw.y = ry;
      rw.h = dataRowH;
      for (int c = 0; c < rw.cells.length; c++) {
        DayCell dc = rw.cells[c];
        dc.x = colX[c];
        dc.y = ry;
        dc.w = colW[c];
        dc.h = dataRowH;
      }
      rw.hrX = colX[6];
      rw.hrY = ry;
      rw.hrW = colW[6];
      rw.hrH = dataRowH;
      ry += dataRowH;
    }

    sp.footY1 = ry;
    sp.footY2 = ry + footRowH;
    sp.tableH = theadH + sp.rows.length * dataRowH + footRowH * 2;
    cursorY = sp.tableY + sp.tableH + sectionGap;
  }

  verifyY = cursorY + sectionGap * 0.15;
  float vRowH = max(30, tableW * 0.042);
  verifyH = max(30, tableW * 0.044) + vRowH * 6 + max(48, tableW * 0.068);

  semTableY = verifyY + verifyH + sectionGap;
  semRowH = max(30, tableW * 0.042);
  float semHeadH = max(34, tableW * 0.046);
  float semColsH = max(30, tableW * 0.042);
  semTableH = semHeadH + semColsH + NUM_STUDENTS * semRowH;

  contentH = semTableY + semTableH + padY + pageMargin + safeBottom;
  maxScroll = max(0, contentH - viewportH);
  scrollY = constrain(scrollY, 0, maxScroll);

  modalW = min(width * 0.92, 680);
  modalH = min(height * 0.56, 500);
  modalX = (width - modalW) * 0.5;
  modalY = (height - modalH) * 0.5;
  layoutModalButtons();
  layoutPeekControls();
}

void layoutModalButtons() {
  float pad = modalW * 0.05;
  float innerW = modalW - pad * 2;
  float gap = innerW * 0.03;

  // Confirm Edit Modal buttons
  float cBtnH = modalH * 0.14;
  float cBtnW = (innerW - gap) * 0.5;
  float cBtnY = modalY + modalH * 0.62;
  confirmStartBtn.x  = modalX + pad;
  confirmStartBtn.y  = cBtnY;
  confirmStartBtn.w  = cBtnW;
  confirmStartBtn.h  = cBtnH;
  confirmCancelBtn.x = modalX + pad + cBtnW + gap;
  confirmCancelBtn.y = cBtnY;
  confirmCancelBtn.w = cBtnW;
  confirmCancelBtn.h = cBtnH;

  // Month Absent Modal (Slider up to 30 days)
  sliderX = modalX + pad;
  sliderY = modalY + modalH * 0.36;
  sliderW = innerW;
  sliderH = modalH * 0.09;

  float row1Y = sliderY + sliderH + modalH * 0.06;
  float qW = (innerW - gap * 3) / 4.0;
  float bH = modalH * 0.11;
  mMinusBtn.x = modalX + pad;                 mMinusBtn.y = row1Y; mMinusBtn.w = qW; mMinusBtn.h = bH;
  mPlusBtn.x  = modalX + pad + (qW + gap);    mPlusBtn.y  = row1Y; mPlusBtn.w  = qW; mPlusBtn.h  = bH;
  mAllPBtn.x  = modalX + pad + (qW + gap)*2;  mAllPBtn.y  = row1Y; mAllPBtn.w  = qW; mAllPBtn.h  = bH;
  mAllABtn.x  = modalX + pad + (qW + gap)*3;  mAllABtn.y  = row1Y; mAllABtn.w  = qW; mAllABtn.h  = bH;

  float row2Y = row1Y + bH + gap;
  float halfW = (innerW - gap) * 0.5;
  mPrevMonthBtn.x = modalX + pad;               mPrevMonthBtn.y = row2Y; mPrevMonthBtn.w = halfW; mPrevMonthBtn.h = bH;
  mNextMonthBtn.x = modalX + pad + halfW + gap; mNextMonthBtn.y = row2Y; mNextMonthBtn.w = halfW; mNextMonthBtn.h = bH;

  float row3Y = row2Y + bH + gap;
  mApplyBtn.x = modalX + pad;               mApplyBtn.y = row3Y; mApplyBtn.w = halfW; mApplyBtn.h = bH;
  mCloseBtn.x = modalX + pad + halfW + gap; mCloseBtn.y = row3Y; mCloseBtn.w = halfW; mCloseBtn.h = bH;

  // Week Absent Modal buttons
  float dW = (innerW - gap * 2) / 3.0;
  float dH = modalH * 0.17;
  float dStartY = modalY + modalH * 0.25;
  for (int i = 0; i < 6; i++) {
    int col = i % 3;
    int row = i / 3;
    wDayToggleBtns[i].x = modalX + pad + col * (dW + gap);
    wDayToggleBtns[i].y = dStartY + row * (dH + gap);
    wDayToggleBtns[i].w = dW;
    wDayToggleBtns[i].h = dH;
  }
  float wRowY = dStartY + 2 * (dH + gap) + modalH * 0.03;
  float wThirdW = (innerW - gap * 2) / 3.0;
  wAllPBtn.x  = modalX + pad;                   wAllPBtn.y  = wRowY; wAllPBtn.w  = wThirdW; wAllPBtn.h  = bH;
  wAllABtn.x  = modalX + pad + wThirdW + gap;   wAllABtn.y  = wRowY; wAllABtn.w  = wThirdW; wAllABtn.h  = bH;
  wCloseBtn.x = modalX + pad + (wThirdW+gap)*2; wCloseBtn.y = wRowY; wCloseBtn.w = wThirdW; wCloseBtn.h = bH;
}

void layoutPeekControls() {
  peekPanelX = max(6, width * 0.015);
  peekPanelY = safeTop + 4;
  peekPanelW = width - peekPanelX * 2;
  peekPanelH = height - peekPanelY - safeBottom - 4;

  float ctrlH = max(42, height * 0.065);
  float ctrlY = peekPanelY + peekPanelH - ctrlH - 8;
  float pad = 8;
  float innerW = peekPanelW - pad * 2;
  float gap = 5;

  // 6 buttons across bottom control bar: PREV, NEXT, SWITCH MODE, ALL P, ALL A, SLIDER, CLOSE -> 7 buttons in 2 rows
  float row1Y = ctrlY - ctrlH - gap;
  float w4 = (innerW - gap * 3) / 4.0;
  float h2 = ctrlH * 0.44;
  pPrevBtn.x = peekPanelX + pad;                 pPrevBtn.y = row1Y; pPrevBtn.w = w4; pPrevBtn.h = h2;
  pNextBtn.x = peekPanelX + pad + (w4+gap);      pNextBtn.y = row1Y; pNextBtn.w = w4; pNextBtn.h = h2;
  pSwitchModeBtn.x = peekPanelX + pad + (w4+gap)*2; pSwitchModeBtn.y = row1Y; pSwitchModeBtn.w = w4; pSwitchModeBtn.h = h2;
  pClosePeekBtn.x  = peekPanelX + pad + (w4+gap)*3; pClosePeekBtn.y  = row1Y; pClosePeekBtn.w  = w4; pClosePeekBtn.h  = h2;

  float row2Y = row1Y + h2 + gap;
  float w3 = (innerW - gap * 2) / 3.0;
  pAllPBtn.x   = peekPanelX + pad;                pAllPBtn.y   = row2Y; pAllPBtn.w   = w3; pAllPBtn.h   = h2;
  pAllABtn.x   = peekPanelX + pad + (w3+gap);     pAllABtn.y   = row2Y; pAllABtn.w   = w3; pAllABtn.h   = h2;
  pSliderBtn.x = peekPanelX + pad + (w3+gap)*2;   pSliderBtn.y = row2Y; pSliderBtn.w = w3; pSliderBtn.h = h2;

  peekBodyY = peekPanelY + max(72, peekPanelH * 0.12);
  peekBodyH = row1Y - peekBodyY - 8;
}

// ---------------- Counting Engine ----------------
void resetCounter(boolean autoStart) {
  curSpell = 0;
  curRow = 0;
  curCol = 0;

  countedTotalDays = 0;
  countedTotalHrs  = 0;
  countedWeekdays  = 0;
  countedSats      = 0;
  countedHolidays  = 0;
  countedLeaves    = 0;

  finishingBeat  = false;
  allDone        = false;
  lastActiveCell = null;
  selectedCell   = null;
  isPlaying      = autoStart;

  for (int s = 0; s < spells.length; s++) {
    Spell sp = spells[s];
    sp.countedDays = 0;
    sp.countedHrs  = 0;
    sp.cumDaysLive = 0;
    sp.cumHrsLive  = 0;
    sp.done        = false;
    for (int r = 0; r < sp.rows.length; r++) {
      WeekRow rw = sp.rows[r];
      rw.countedDays = 0;
      rw.countedHrs  = 0;
      rw.done        = false;
      for (int c = 0; c < rw.cells.length; c++) {
        DayCell dc = rw.cells[c];
        dc.visited  = false;
        dc.tallied  = false;
        dc.scanning = false;
      }
    }
  }

  scrollY = 0;
  lastStepTime = millis();
  nextDelay = 180;
  statusMsg = "ALL PRESENT (100% P) • TAP DATE / WEEK / MONTH TO PEEK & EDIT";
}

void advanceOneCell() {
  if (lastActiveCell != null) lastActiveCell.scanning = false;

  if (finishingBeat) {
    finishingBeat = false;
    allDone = true;
    isPlaying = false;
    lastActiveCell = null;
    int pHrs = getStudentTotalPresentHrs(activeStudent);
    statusMsg = "TALLY OK: 80/80 DAYS • " + studentNames[activeStudent]
              + " P: " + pHrs + "/640 HRS (" + nf(pHrs * 100.0 / 640.0, 0, 1) + "%)";
    return;
  }

  if (curSpell >= spells.length) {
    allDone = true;
    isPlaying = false;
    return;
  }

  Spell sp = spells[curSpell];
  WeekRow rw = sp.rows[curRow];
  DayCell dc = rw.cells[curCol];

  dc.visited = true;
  dc.scanning = true;
  lastActiveCell = dc;

  if (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT) {
    dc.tallied = true;
    rw.countedDays++;
    rw.countedHrs = rw.countedDays * HOURS_PER_DAY;
    sp.countedDays++;
    sp.countedHrs = sp.countedDays * HOURS_PER_DAY;
    countedTotalDays++;
    countedTotalHrs = countedTotalDays * HOURS_PER_DAY;
    sp.cumDaysLive = countedTotalDays;
    sp.cumHrsLive = countedTotalHrs;

    if (dc.type == TYPE_WORK) countedWeekdays++;
    else countedSats++;

    int dayP = getDayPresentHrs(activeStudent, dc.cumDayNum);
    statusMsg = dc.label + " • " + studentNames[activeStudent]
              + "  |  " + (dayP == 8 ? "8P (PRESENT)" : "8A (ABSENT)")
              + "  |  #" + countedTotalDays + " (" + countedTotalHrs + " HRS)";
    nextDelay = WORK_DELAYS[speedMode];
  } else if (dc.type == TYPE_HOLIDAY) {
    countedHolidays++;
    statusMsg = "HOLIDAY: " + dc.label + " (Skipped • 0 Hrs)";
    nextDelay = SKIP_DELAYS[speedMode];
  } else {
    countedLeaves++;
    statusMsg = "LEAVE: " + DAY_NAMES[curCol] + " (---- • Skipped)";
    nextDelay = SKIP_DELAYS[speedMode];
  }

  curCol++;
  if (curCol >= 6) {
    rw.done = true;
    curCol = 0;
    curRow++;
    if (curRow >= sp.rows.length) {
      sp.done = true;
      sp.cumDaysLive = countedTotalDays;
      sp.cumHrsLive = countedTotalHrs;
      curRow = 0;
      curSpell++;
      if (curSpell >= spells.length) {
        finishingBeat = true;
        nextDelay = max(260, WORK_DELAYS[speedMode] * 2);
      }
    }
  }
}

// ---------------- Rendering: Fixed Top HUD & Controls ----------------
void drawTopBar(float pulse, boolean blinkOn) {
  useSansFont();

  noStroke();
  fill(20, 26, 36);
  rect(0, 0, width, topBarH);

  float prog = (totalExpectedDays > 0) ? (countedTotalDays / (float)totalExpectedDays) : 0;
  fill(46, 56, 74);
  rect(0, topBarH - 5, width, 5);
  fill(allDone ? color(40, 195, 110) : color(245, 185, 50));
  rect(0, topBarH - 5, width * constrain(prog, 0, 1), 5);

  float barBodyH = topBarH - safeTop;
  float line1Y = safeTop + barBodyH * 0.14;
  float line2Y = safeTop + barBodyH * 0.32;

  int stuPHrs = getStudentTotalPresentHrs(activeStudent);
  int stuAHrs = 640 - stuPHrs;
  float pct = stuPHrs * 100.0 / 640.0;

  float hudSize = max(13, min(26, width * 0.030));
  textAlign(LEFT, CENTER);
  String countBanner = studentNames[activeStudent]
                     + "  |  P: " + stuPHrs + "/640  A: " + stuAHrs
                     + "  (" + nf(pct, 0, 1) + "%)";
  fill(255);
  drawBoldText(countBanner, width * 0.025, line1Y, width * 0.67, hudSize);

  float badgeW = width * 0.27;
  float badgeH = barBodyH * 0.17;
  float badgeX = width * 0.975 - badgeW;
  float badgeY = line1Y - badgeH * 0.5;
  int badgeCol;
  String badgeTxt;
  if (allDone) {
    badgeCol = (blinkAll && blinkOn) ? color(34, 185, 102) : color(22, 130, 72);
    badgeTxt = editingUnlocked ? "EDITING ON" : "TALLIED ✓";
  } else if (isPlaying) {
    badgeCol = lerpColor(color(210, 135, 18), color(245, 195, 55), pulse);
    badgeTxt = "COUNTING...";
  } else {
    badgeCol = color(95, 108, 128);
    badgeTxt = "PAUSED";
  }
  noStroke();
  fill(badgeCol);
  rect(badgeX, badgeY, badgeW, badgeH, 6);
  fill(allDone || !isPlaying ? color(255) : color(20));
  textAlign(CENTER, CENTER);
  drawBoldText(badgeTxt, badgeX + badgeW * 0.5, line1Y, badgeW - 10, max(10, hudSize * 0.76));

  textAlign(LEFT, CENTER);
  fill(editingUnlocked ? color(170, 240, 195) : color(255, 225, 120));
  drawFittedText(statusMsg, width * 0.025, line2Y, width * 0.95, max(10.5, width * 0.021));

  // Row 3 buttons
  buttons[0].label = allDone ? "REPLAY" : (isPlaying ? "PAUSE" : "PLAY");
  buttons[0].active = isPlaying || allDone;
  buttons[1].label = "RESTART";
  buttons[1].active = false;
  buttons[2].label = blinkAll ? "BLINK: ON" : "BLINK: OFF";
  buttons[2].active = blinkAll;
  buttons[3].label = "SPD: " + SPEED_LABELS[speedMode];
  buttons[3].active = (speedMode >= 2);
  buttons[4].label = autoScroll ? "AUTO: ON" : "AUTO: OFF";
  buttons[4].active = autoScroll;

  // Row 4 buttons
  buttons[5].label = "◀ PREV STU";
  buttons[5].active = false;
  buttons[6].label = "NEXT STU ▶";
  buttons[6].active = false;
  buttons[7].label = editingUnlocked ? "EDIT A / MONTH" : "START EDITING";
  buttons[7].active = editingUnlocked;
  buttons[8].label = "ALL 17 SEM";
  buttons[8].active = false;

  textAlign(CENTER, CENTER);
  for (int i = 0; i < buttons.length; i++) {
    TouchButton b = buttons[i];
    if (i == 7) {
      fill(editingUnlocked ? color(210, 50, 50) : color(26, 130, 82));
    } else if (i == 8) {
      fill(0, 48, 143);
    } else if (i == 0 && allDone) {
      fill(36, 165, 92);
    } else if (i == 0 && isPlaying) {
      fill(205, 130, 24);
    } else if (i == 2 && blinkAll) {
      fill(blinkOn ? color(38, 155, 92) : color(28, 122, 72));
    } else if (b.active) {
      fill(56, 112, 175);
    } else {
      fill(55, 65, 82);
    }
    stroke(120, 136, 160);
    strokeWeight(1);
    rect(b.x, b.y, b.w, b.h, 6);

    noStroke();
    fill(255);
    drawBoldText(b.label, b.x + b.w * 0.5, b.y + b.h * 0.5, b.w - 6, max(9.5, b.h * 0.36));
  }
}

void drawScrollbar() {
  if (maxScroll <= 0) return;
  float trackX = width - 7;
  float trackY = viewportY + 6;
  float trackH = viewportH - 12;
  float thumbH = max(36, trackH * (viewportH / contentH));
  float ratio = scrollY / maxScroll;
  float thumbY = trackY + ratio * (trackH - thumbH);

  noStroke();
  fill(0, 0, 0, 28);
  rect(trackX, trackY, 4, trackH, 2);
  fill(45, 55, 72, 140);
  rect(trackX, thumbY, 4, thumbH, 2);
}

// ---------------- Rendering: Circular Document Sheet ----------------
void drawDocumentSheet(float pulse, boolean blinkOn) {
  useSerifFont();

  float sheetY = pageMargin;
  float sheetH = contentH - pageMargin * 2 - safeBottom;

  noStroke();
  fill(0, 0, 0, 24);
  rect(pageX + 3, sheetY + 4, pageW, sheetH, 2);

  fill(255);
  stroke(215);
  strokeWeight(1);
  rect(pageX, sheetY, pageW, sheetH);

  drawCircularHeader(sheetY + padY);

  for (int s = 0; s < spells.length; s++) {
    drawSpellSection(spells[s], s, pulse, blinkOn);
  }

  drawGrandVerificationBox(pulse, blinkOn);
  drawSemesterStudentsTable(pulse, blinkOn);
}

void drawCircularHeader(float startY) {
  useSerifFont();

  // College Name Line (from image)
  String collegeStr = "868 – MAHARAJA POLYTECHNIC COLLEGE, S V MANGALAM";
  float collegeSize = max(12, tableW * 0.025);
  fill(17);
  noStroke();
  textAlign(CENTER, BASELINE);
  drawBoldText(collegeStr, tableX + tableW * 0.5, startY + collegeSize * 1.15, tableW * 0.98, collegeSize);

  // Title + Date Line
  String titleStr = "E-GOVERNANCE CIRCULAR";
  String dateStr  = "23.11.26";
  float titleSize = max(13, tableW * 0.027);
  float gap = tableW * 0.06;

  textSize(titleSize);
  float tw1 = textWidth(titleStr);
  float tw2 = textWidth(dateStr);
  float maxAllowed = tableW * 0.96;
  if (tw1 + gap + tw2 > maxAllowed) {
    titleSize *= maxAllowed / (tw1 + gap + tw2);
    textSize(titleSize);
    tw1 = textWidth(titleStr);
    tw2 = textWidth(dateStr);
  }

  float rowX = tableX + (tableW - (tw1 + gap + tw2)) * 0.5;
  float titleBaseline = startY + collegeSize * 1.15 + titleSize * 1.45;

  fill(17);
  textAlign(LEFT, BASELINE);
  drawBoldTextRaw(titleStr, rowX, titleBaseline, titleSize);
  stroke(17);
  strokeWeight(max(1.0, titleSize * 0.055));
  float ulY = titleBaseline + max(2, titleSize * 0.14);
  line(rowX, ulY, rowX + tw1, ulY);

  noStroke();
  drawBoldTextRaw(dateStr, rowX + tw1 + gap, titleBaseline, titleSize);

  float descSize = max(11.0, tableW * 0.0210);
  float descY = titleBaseline + titleSize * 1.10;
  float lineH = descSize * 1.40;
  drawUnderlinedDescription(tableX + tableW * 0.01, descY, tableW * 0.98, descSize, lineH);
}

void drawUnderlinedDescription(float x, float y, float maxW, float txtSize, float lineH) {
  textSize(txtSize);
  textAlign(LEFT, BASELINE);
  float spaceW = textWidth(" ");
  float cx = x;
  float cy = y;

  for (int i = 0; i < descTokens.length; i++) {
    DescToken tok = descTokens[i];
    float ww = textWidth(tok.word);
    if (cx > x && cx + ww > x + maxW) {
      cx = x;
      cy += lineH;
    }
    fill(17);
    noStroke();
    text(tok.word, cx, cy);

    if (tok.underline) {
      float ulEnd = cx + ww;
      if (i + 1 < descTokens.length && descTokens[i + 1].underline && cx + ww + spaceW + textWidth(descTokens[i + 1].word) <= x + maxW) {
        ulEnd += spaceW + 1;
      }
      stroke(17);
      strokeWeight(max(0.9, txtSize * 0.055));
      float ulY = cy + max(1.6, txtSize * 0.13);
      line(cx, ulY, ulEnd, ulY);
    }
    cx += ww + spaceW;
  }
}

void drawSpellSection(Spell sp, int spellIdx, float pulse, boolean blinkOn) {
  useSerifFont();

  float headSize = max(11.5, tableW * 0.0215);
  fill(17);
  noStroke();
  textAlign(LEFT, BOTTOM);
  drawBoldText(sp.heading + "  [TAP TO PEEK MONTH]", tableX, sp.tableY - 5, tableW * 0.62, headSize);

  int spPHrs = getSpellPresentHrs(activeStudent, sp);
  int spADays = getSpellAbsentDays(activeStudent, sp);
  useSansFont();
  fill(spADays > 0 ? COL_ABSENT_RED : COL_PRESENT_BLUE);
  textAlign(RIGHT, BOTTOM);
  drawBoldText(studentNames[activeStudent] + " P:" + spPHrs + "/" + sp.expectedHrs + "H  A:" + spADays + "D",
               tableX + tableW, sp.tableY - 5, tableW * 0.36, max(9.2, headSize * 0.78));
  useSerifFont();

  float thSize = max(9.5, tableW * 0.0175);
  for (int c = 0; c < 7; c++) {
    fill(248, 248, 248);
    stroke(0);
    strokeWeight(1.1);
    rect(colX[c], sp.tableY, colW[c], theadH);

    fill(17);
    noStroke();
    textAlign(CENTER, CENTER);
    String hLabel = (c < 6) ? DAY_NAMES[c] : "Work Hrs";
    drawBoldText(hLabel, colX[c] + colW[c] * 0.5, sp.tableY + theadH * 0.5, colW[c] - 6, thSize);
  }

  for (int r = 0; r < sp.rows.length; r++) {
    WeekRow rw = sp.rows[r];
    for (int c = 0; c < 6; c++) {
      drawDayCell(rw.cells[c], pulse, blinkOn);
    }

    float hx = rw.hrX, hy = rw.hrY, hw = rw.hrW, hh = rw.hrH;
    int wkPHrs = getWeekPresentHrs(activeStudent, rw);
    int wkAHrs = rw.expectedHrs - wkPHrs;
    int wkCumExp = getWeekCumExpectedHrs(spellIdx, r);
    int wkCumP   = getWeekCumPresentHrs(activeStudent, spellIdx, r);

    boolean rowFullMatch = rw.done && (rw.countedHrs == rw.expectedHrs);
    int hrBg = color(255);
    if (wkAHrs > 0) {
      hrBg = color(255, 232, 232);
    } else if (rowFullMatch) {
      hrBg = (blinkAll && blinkOn) ? color(210, 245, 222) : color(232, 250, 238);
    } else if (rw.countedHrs > 0) {
      hrBg = color(255, 247, 214);
    }

    fill(hrBg);
    stroke(0);
    strokeWeight(1.1);
    rect(hx, hy, hw, hh);

    noStroke();
    textAlign(CENTER, CENTER);
    useSansFont();
    fill(COL_PRESENT_BLUE);
    drawBoldText(wkPHrs + "/" + rw.expectedHrs + " H", hx + hw * 0.5, hy + hh * 0.24, hw - 6, max(9.0, hw * 0.155));

    fill(wkAHrs > 0 ? COL_ABSENT_RED : color(20, 120, 56));
    drawBoldText(wkAHrs > 0 ? ("A: " + wkAHrs + " H") : "100% P", hx + hw * 0.5, hy + hh * 0.48, hw - 6, max(7.8, hw * 0.120));

    fill(40, 60, 95);
    drawFittedText("CUM:" + wkCumP + "/" + wkCumExp, hx + hw * 0.5, hy + hh * 0.70, hw - 6, max(7.2, hw * 0.105));

    fill(110);
    drawFittedText("TAP PEEK WK", hx + hw * 0.5, hy + hh * 0.88, hw - 6, max(6.6, hw * 0.092));
    useSerifFont();
  }

  float fy1 = sp.footY1;
  float fy2 = sp.footY2;

  float leftLabelW  = colW[0] + colW[1] + colW[2];
  float leftValX    = colX[3];
  float leftValW    = colW[3];
  float rightLabelX = colX[4];
  float rightLabelW = colW[4] + colW[5];
  float rightValX   = colX[6];
  float rightValW   = colW[6];

  boolean monthDaysOk = sp.done && (sp.countedDays == sp.refMonthDays);
  boolean monthHrsOk  = sp.done && (sp.countedHrs  == sp.refMonthHrs);
  boolean cumDaysOk   = sp.done && (sp.cumDaysLive == sp.refCumDays);
  boolean cumHrsOk    = sp.done && (sp.cumHrsLive  == sp.refCumHrs);

  int footOkBg = (blinkAll && blinkOn) ? color(198, 242, 212) : color(226, 248, 233);
  int footWaitBg = color(255);
  int footActiveBg = color(255, 247, 215);

  float lblLeftSize  = max(8.5, tableW * 0.0170);
  float lblRightSize = max(8.0, tableW * 0.0156);
  float valSize      = max(9.0, tableW * 0.0182);

  int cumPHrs = 0;
  for (int i = 0; i <= spellIdx; i++) {
    cumPHrs += getSpellPresentHrs(activeStudent, spells[i]);
  }
  int spAHrs = sp.expectedHrs - spPHrs;

  // Footer Row 1: DAYS (Tap to open Month Peek)
  fill(255); stroke(0); strokeWeight(1.1);
  rect(colX[0], fy1, leftLabelW, footRowH);
  fill(17); noStroke(); textAlign(LEFT, CENTER);
  drawBoldText("TOTAL WORKING DAYS (Month)", colX[0] + 8, fy1 + footRowH * 0.5, leftLabelW - 14, lblLeftSize);

  fill(monthDaysOk ? footOkBg : (sp.countedDays > 0 ? footActiveBg : footWaitBg));
  stroke(0); strokeWeight(1.1);
  rect(leftValX, fy1, leftValW, footRowH);
  fill(monthDaysOk ? color(10, 95, 42) : color(17));
  noStroke(); textAlign(CENTER, CENTER);
  drawBoldText(sp.countedDays + " DAYS", leftValX + leftValW * 0.5, fy1 + footRowH * 0.40, leftValW - 8, valSize);
  useSansFont(); fill(120);
  drawFittedText("REF: " + sp.refMonthDays, leftValX + leftValW * 0.5, fy1 + footRowH * 0.76, leftValW - 8, max(7.0, footRowH * 0.19));
  useSerifFont();

  fill(255); stroke(0); strokeWeight(1.1);
  rect(rightLabelX, fy1, rightLabelW, footRowH);
  fill(17); noStroke(); textAlign(CENTER, CENTER);
  drawBoldText("TOTAL WORKING DAYS (CUM)", rightLabelX + rightLabelW * 0.5, fy1 + footRowH * 0.5, rightLabelW - 10, lblRightSize);

  fill(cumDaysOk ? footOkBg : (sp.cumDaysLive > 0 ? footActiveBg : footWaitBg));
  stroke(0); strokeWeight(1.1);
  rect(rightValX, fy1, rightValW, footRowH);
  fill(cumDaysOk ? color(10, 95, 42) : color(17));
  noStroke(); textAlign(CENTER, CENTER);
  drawBoldText(sp.cumDaysLive + " DAYS", rightValX + rightValW * 0.5, fy1 + footRowH * 0.40, rightValW - 6, valSize * 0.92);
  useSansFont(); fill(120);
  drawFittedText("REF: " + sp.refCumDays, rightValX + rightValW * 0.5, fy1 + footRowH * 0.76, rightValW - 6, max(7.0, footRowH * 0.19));
  useSerifFont();

  // Footer Row 2: HOURS (Tap to peek month or assign monthly Absent A up to 30 days)
  fill(255); stroke(0); strokeWeight(1.1);
  rect(colX[0], fy2, leftLabelW, footRowH);
  fill(17); noStroke(); textAlign(LEFT, CENTER);
  drawBoldText("TOTAL WORK HRS (Month • Tap Peek / Edit A)", colX[0] + 8, fy2 + footRowH * 0.5, leftLabelW - 14, lblLeftSize);

  fill(spAHrs > 0 ? color(255, 230, 230) : (monthHrsOk ? footOkBg : footWaitBg));
  stroke(0); strokeWeight(1.1);
  rect(leftValX, fy2, leftValW, footRowH);
  useSansFont();
  fill(COL_PRESENT_BLUE); noStroke(); textAlign(CENTER, CENTER);
  drawBoldText("P: " + spPHrs + "/" + sp.expectedHrs, leftValX + leftValW * 0.5, fy2 + footRowH * 0.36, leftValW - 8, valSize * 0.92);
  fill(spAHrs > 0 ? COL_ABSENT_RED : color(20, 120, 56));
  drawBoldText("A: " + spAHrs + " HRS", leftValX + leftValW * 0.5, fy2 + footRowH * 0.74, leftValW - 8, max(7.5, footRowH * 0.21));
  useSerifFont();

  fill(255); stroke(0); strokeWeight(1.1);
  rect(rightLabelX, fy2, rightLabelW, footRowH);
  fill(17); noStroke(); textAlign(CENTER, CENTER);
  drawBoldText("TOTAL WORK HRS (CUM)", rightLabelX + rightLabelW * 0.5, fy2 + footRowH * 0.5, rightLabelW - 10, lblRightSize);

  fill(cumHrsOk ? footOkBg : (sp.cumHrsLive > 0 ? footActiveBg : footWaitBg));
  stroke(0); strokeWeight(1.1);
  rect(rightValX, fy2, rightValW, footRowH);
  useSansFont();
  fill(COL_PRESENT_BLUE); noStroke(); textAlign(CENTER, CENTER);
  drawBoldText("P: " + cumPHrs, rightValX + rightValW * 0.5, fy2 + footRowH * 0.36, rightValW - 6, valSize * 0.90);
  fill(100);
  drawFittedText("/" + sp.refCumHrs + " H", rightValX + rightValW * 0.5, fy2 + footRowH * 0.74, rightValW - 6, max(7.2, footRowH * 0.19));
  useSerifFont();
}

void drawDayCell(DayCell dc, float pulse, boolean blinkOn) {
  int bgCol = color(255);
  int fgCol = color(17);
  boolean isBold = false;
  int borderCol = color(0);
  float borderW = 1.1;

  boolean isWork = (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT);
  boolean isP = isWork ? dayPresent[activeStudent][dc.cumDayNum - 1] : true;

  if (dc.type == TYPE_LEAVE) {
    bgCol = dc.scanning ? color(218, 224, 232) : color(242, 242, 242);
    fgCol = color(75, 75, 75);
    isBold = true;
  } else if (dc.type == TYPE_HOLIDAY) {
    bgCol = dc.scanning ? color(255, 205, 205) : color(242, 236, 236);
    fgCol = color(140, 22, 22);
    isBold = true;
  } else if (dc.scanning) {
    bgCol = blinkOn ? color(255, 214, 52) : color(255, 240, 145);
    fgCol = color(10);
    isBold = true;
    borderCol = color(205, 110, 0);
    borderW = 2.6;
  } else if (!isP) {
    bgCol = color(255, 224, 224);
    fgCol = COL_ABSENT_RED;
    isBold = true;
  } else if (dc.tallied) {
    if (dc.type == TYPE_WORK_SAT) {
      bgCol = blinkAll ? lerpColor(color(255, 234, 175), color(255, 198, 72), blinkOn ? 0.9 : pulse * 0.4) : color(255, 234, 175);
      fgCol = color(75, 38, 0);
      isBold = true;
    } else {
      bgCol = blinkAll ? lerpColor(color(232, 250, 238), color(182, 238, 198), blinkOn ? 0.7 : pulse * 0.25) : color(226, 248, 232);
      fgCol = color(10, 62, 28);
    }
  } else if (dc.type == TYPE_WORK_SAT) {
    bgCol = color(255);
    fgCol = color(17);
    isBold = true;
  }

  if (dc == selectedCell) {
    borderCol = isP ? COL_PRESENT_BLUE : COL_ABSENT_RED;
    borderW = 3.0;
  }

  fill(bgCol);
  stroke(borderCol);
  strokeWeight(borderW);
  rect(dc.x, dc.y, dc.w, dc.h);

  noStroke();
  fill(fgCol);
  textAlign(CENTER, CENTER);

  if (dc.type == TYPE_HOLIDAY) {
    float holSize = max(8.5, dc.w * 0.135);
    String[] parts = split(dc.label, ' ');
    if (parts.length == 2) {
      drawBoldText(parts[0], dc.x + dc.w * 0.5, dc.y + dc.h * 0.36, dc.w - 8, holSize);
      drawBoldText(parts[1], dc.x + dc.w * 0.5, dc.y + dc.h * 0.66, dc.w - 8, holSize);
    } else {
      drawBoldText(dc.label, dc.x + dc.w * 0.5, dc.y + dc.h * 0.50, dc.w - 8, holSize);
    }
  } else if (dc.type == TYPE_LEAVE) {
    drawBoldText(dc.label, dc.x + dc.w * 0.5, dc.y + dc.h * 0.50, dc.w - 8, max(9.5, dc.w * 0.15));
  } else {
    useSansFont();
    float badgeSize = max(6.8, dc.h * 0.14);
    textAlign(LEFT, TOP);
    fill(dc.type == TYPE_WORK_SAT ? color(120, 62, 0) : color(20, 90, 48));
    drawFittedText("M:" + dc.monthDayNum, dc.x + 3, dc.y + 2, dc.w * 0.45, badgeSize);

    textAlign(RIGHT, TOP);
    fill(dc.scanning ? color(160, 45, 0) : (isP ? color(12, 92, 42) : COL_ABSENT_RED));
    drawBoldText("#" + dc.cumDayNum, dc.x + dc.w - 3, dc.y + 2, dc.w * 0.50, badgeSize);

    textAlign(CENTER, CENTER);
    fill(fgCol);
    float dtY = dc.y + dc.h * 0.30;
    float dtSize = max(8.2, dc.w * 0.138);
    if (isBold) drawBoldText(dc.label, dc.x + dc.w * 0.5, dtY, dc.w - 6, dtSize);
    else drawFittedText(dc.label, dc.x + dc.w * 0.5, dtY, dc.w - 6, dtSize);

    // 8 Period Boxes (4 cols x 2 rows) — always ALL P (Blue) or ALL A (Red)
    float gridX = dc.x + 3;
    float gridW = dc.w - 6;
    float gridY = dc.y + dc.h * 0.44;
    float gridH = dc.h * 0.50;
    float cellW = gridW / 4.0;
    float cellH = gridH / 2.0;

    for (int p = 0; p < PERIODS_PER_DAY; p++) {
      int pCol = p % 4;
      int pRow = p / 4;
      float px = gridX + pCol * cellW;
      float py = gridY + pRow * cellH;

      fill(isP ? color(232, 240, 255) : color(255, 220, 220));
      stroke(isP ? color(135, 160, 215) : color(235, 120, 120));
      strokeWeight(0.6);
      rect(px, py, cellW, cellH);

      noStroke();
      fill(isP ? COL_PRESENT_BLUE : COL_ABSENT_RED);
      textAlign(CENTER, CENTER);
      drawBoldText(isP ? "P" : "A", px + cellW * 0.5, py + cellH * 0.52, cellW - 1, max(7.0, cellH * 0.72));
    }
    useSerifFont();
  }
}

// ---------------- Rendering: Final Grand Verification Box ----------------
void drawGrandVerificationBox(float pulse, boolean blinkOn) {
  useSansFont();

  float x = tableX, y = verifyY, w = tableW;
  float titleH = max(30, w * 0.044);
  float rH = max(30, w * 0.042);

  fill(250, 252, 255);
  stroke(25, 35, 52);
  strokeWeight(1.5);
  rect(x, y, w, verifyH);

  int headBg = allDone ? ((blinkAll && blinkOn) ? color(22, 138, 72) : color(16, 108, 56)) : color(25, 35, 52);
  fill(headBg); noStroke();
  rect(x, y, w, titleH);

  fill(255); textAlign(CENTER, CENTER);
  drawBoldText(
    allDone ? "FINAL TALLY VERIFICATION — ALL 80 DAYS / 640 HRS MATCHED ✓"
            : "LIVE SPELL-BY-SPELL TALLY VERIFICATION (REF vs COUNTED)",
    x + w * 0.5, y + titleH * 0.5, w - 16, max(10, w * 0.019)
  );

  float[] vw = { w * 0.28, w * 0.145, w * 0.145, w * 0.145, w * 0.145, w * 0.14 };
  String[] vh = { "SPELL", "M. DAYS", "M. HRS", "CUM DAYS", "CUM HRS", "STATUS" };

  float cy = y + titleH;
  float cx = x;
  for (int c = 0; c < 6; c++) {
    fill(232, 238, 246); stroke(160, 170, 185); strokeWeight(1);
    rect(cx, cy, vw[c], rH);
    fill(22, 30, 44); noStroke(); textAlign(CENTER, CENTER);
    drawBoldText(vh[c], cx + vw[c] * 0.5, cy + rH * 0.5, vw[c] - 8, max(8.5, w * 0.016));
    cx += vw[c];
  }
  cy += rH;

  for (int s = 0; s < spells.length; s++) {
    Spell sp = spells[s];
    boolean ok = sp.done && sp.countedDays == sp.refMonthDays && sp.countedHrs == sp.refMonthHrs;
    int rowBg = ok ? ((blinkAll && blinkOn) ? color(206, 246, 218) : color(230, 250, 236))
                   : ((s == curSpell && !allDone) ? color(255, 246, 212) : color(255));
    String statusStr = ok ? "MATCH ✓" : ((s == curSpell && !allDone) ? "COUNTING" : "WAITING");
    String[] vals = {
      sp.shortName,
      sp.countedDays + " / " + sp.refMonthDays,
      sp.countedHrs  + " / " + sp.refMonthHrs,
      sp.cumDaysLive + " / " + sp.refCumDays,
      sp.cumHrsLive  + " / " + sp.refCumHrs,
      statusStr
    };

    cx = x;
    for (int c = 0; c < 6; c++) {
      fill(rowBg); stroke(170, 178, 192); strokeWeight(1);
      rect(cx, cy, vw[c], rH);
      fill(ok ? color(12, 95, 42) : color(30)); noStroke();
      if (c == 0) {
        textAlign(LEFT, CENTER);
        drawBoldText(vals[c], cx + 8, cy + rH * 0.5, vw[c] - 12, max(8.5, w * 0.016));
      } else {
        textAlign(CENTER, CENTER);
        if (c == 5) drawBoldText(vals[c], cx + vw[c] * 0.5, cy + rH * 0.5, vw[c] - 8, max(8.0, w * 0.015));
        else drawFittedText(vals[c], cx + vw[c] * 0.5, cy + rH * 0.5, vw[c] - 8, max(8.5, w * 0.016));
      }
      cx += vw[c];
    }
    cy += rH;
  }

  boolean grandOk = allDone && countedTotalDays == totalExpectedDays && countedTotalHrs == totalExpectedHrs;
  int gtBg = grandOk ? ((blinkAll && blinkOn) ? color(166, 236, 186) : color(205, 244, 216)) : color(240, 244, 248);
  String[] gtVals = {
    "GRAND TOTAL",
    countedTotalDays + " / " + totalExpectedDays,
    countedTotalHrs  + " / " + totalExpectedHrs,
    countedTotalDays + " / 80",
    countedTotalHrs  + " / 640",
    grandOk ? "TALLY OK ✓" : (countedTotalDays + " / 80")
  };

  cx = x;
  for (int c = 0; c < 6; c++) {
    fill(gtBg); stroke(30, 42, 60); strokeWeight(1.2);
    rect(cx, cy, vw[c], rH);
    fill(grandOk ? color(8, 76, 34) : color(18, 25, 38)); noStroke();
    if (c == 0) {
      textAlign(LEFT, CENTER);
      drawBoldText(gtVals[c], cx + 8, cy + rH * 0.5, vw[c] - 12, max(9.0, w * 0.0165));
    } else {
      textAlign(CENTER, CENTER);
      drawBoldText(gtVals[c], cx + vw[c] * 0.5, cy + rH * 0.5, vw[c] - 8, max(8.5, w * 0.016));
    }
    cx += vw[c];
  }
  cy += rH;

  float remH = (y + verifyH) - cy;
  fill(248, 250, 252); stroke(170, 178, 192); strokeWeight(1);
  rect(x, cy, w, remH);
  noStroke(); fill(35, 44, 58); textAlign(CENTER, CENTER);
  String lineA = "Working Weekdays: " + countedWeekdays + "/" + totalExpectedWeekdays
               + "   |   Working Saturdays: " + countedSats + "/" + totalExpectedSats
               + "   |   Total Working Days: " + countedTotalDays + "/" + totalExpectedDays;
  String lineB = "Holidays Skipped: " + countedHolidays + "/" + totalExpectedHolidays
               + "   |   Leave Cells (----): " + countedLeaves + "/" + totalExpectedLeaves
               + "   |   Total Grid Cells Checked: " + (countedTotalDays + countedHolidays + countedLeaves) + "/" + totalGridCells;
  drawBoldText(lineA, x + w * 0.5, cy + remH * 0.34, w - 16, max(8.5, w * 0.0165));
  fill(65, 76, 94);
  drawFittedText(lineB, x + w * 0.5, cy + remH * 0.70, w - 16, max(8.0, w * 0.0155));
}

// ---------------- Rendering: 17-Student Semester Summary Table ----------------
void drawSemesterStudentsTable(float pulse, boolean blinkOn) {
  useSansFont();

  float x = tableX, y = semTableY, w = tableW;
  float headH = max(34, w * 0.046);
  float colsH = max(30, w * 0.042);

  fill(255); stroke(0, 48, 143); strokeWeight(1.5);
  rect(x, y, w, semTableH);

  fill(COL_PRESENT_BLUE); noStroke();
  rect(x, y, w, headH);
  fill(255); textAlign(CENTER, CENTER);
  drawBoldText("SEMESTER ATTENDANCE SUMMARY — ALL 17 STUDENTS (TAP ROW TO SELECT)",
               x + w * 0.5, y + headH * 0.5, w - 12, max(9.5, w * 0.0185));

  float[] sw = { w * 0.14, w * 0.11, w * 0.11, w * 0.11, w * 0.10, w * 0.15, w * 0.13, w * 0.15 };
  String[] sh = { "STUDENT", "NOV-DEC", "JAN", "FEB", "MAR", "TOTAL P", "TOTAL A", "ATTEND %" };

  float cy = y + headH;
  float cx = x;
  for (int c = 0; c < 8; c++) {
    fill(232, 238, 248); stroke(160); strokeWeight(0.9);
    rect(cx, cy, sw[c], colsH);
    fill(18, 28, 44); noStroke(); textAlign(CENTER, CENTER);
    drawBoldText(sh[c], cx + sw[c] * 0.5, cy + colsH * 0.5, sw[c] - 4, max(8.0, w * 0.014));
    cx += sw[c];
  }
  cy += colsH;

  for (int st = 0; st < NUM_STUDENTS; st++) {
    boolean isSel = (st == activeStudent);
    int sp1 = getSpellPresentHrs(st, spells[0]);
    int sp2 = getSpellPresentHrs(st, spells[1]);
    int sp3 = getSpellPresentHrs(st, spells[2]);
    int sp4 = getSpellPresentHrs(st, spells[3]);
    int totP = sp1 + sp2 + sp3 + sp4;
    int totA = 640 - totP;
    float pct = totP * 100.0 / 640.0;

    int rBg = isSel ? color(220, 234, 255) : ((st % 2 == 0) ? color(255) : color(246, 248, 252));
    String[] vals = {
      studentNames[st],
      sp1 + "/232",
      sp2 + "/152",
      sp3 + "/176",
      sp4 + "/80",
      totP + "/640",
      totA + " H",
      nf(pct, 0, 1) + "%"
    };

    cx = x;
    for (int c = 0; c < 8; c++) {
      fill(rBg); stroke(180); strokeWeight(0.8);
      rect(cx, cy, sw[c], semRowH);
      noStroke();
      if (c == 5) fill(COL_PRESENT_BLUE);
      else if (c == 6) fill(totA > 0 ? COL_ABSENT_RED : color(20, 120, 56));
      else if (c == 7) fill(pct >= 75.0 ? color(12, 110, 48) : COL_ABSENT_RED);
      else fill(isSel ? COL_PRESENT_BLUE : color(25));

      textAlign(CENTER, CENTER);
      if (c == 0 || c == 5 || c == 6 || c == 7) {
        drawBoldText(vals[c], cx + sw[c] * 0.5, cy + semRowH * 0.5, sw[c] - 4, max(8.0, w * 0.0145));
      } else {
        drawFittedText(vals[c], cx + sw[c] * 0.5, cy + semRowH * 0.5, sw[c] - 4, max(7.8, w * 0.0138));
      }
      cx += sw[c];
    }
    cy += semRowH;
  }
}

// ---------------- Rendering: Register Peek Pages (Week & Month) ----------------
void drawRegisterPeekModal(float pulse, boolean blinkOn) {
  noStroke();
  fill(0, 0, 0, 150);
  rect(0, 0, width, height);

  // Register book sheet panel
  fill(252, 251, 246);
  stroke(25, 35, 52);
  strokeWeight(2);
  rect(peekPanelX, peekPanelY, peekPanelW, peekPanelH, 8);

  // Top binder strip
  fill(COL_PRESENT_BLUE);
  noStroke();
  rect(peekPanelX, peekPanelY, peekPanelW, max(34, peekPanelH * 0.055), 8, 8, 0, 0);

  fill(255);
  useSerifFont();
  textAlign(CENTER, CENTER);
  String topTitle = (peekMode == 1)
      ? "MAHARAJA POLYTECHNIC COLLEGE — WEEKLY ATTENDANCE REGISTER PEEK"
      : "MAHARAJA POLYTECHNIC COLLEGE — MONTHLY ATTENDANCE REGISTER PEEK";
  drawBoldText(topTitle, peekPanelX + peekPanelW * 0.5, peekPanelY + max(34, peekPanelH * 0.055) * 0.5,
               peekPanelW - 20, max(10.5, peekPanelW * 0.024));

  float subH = max(30, peekPanelH * 0.05);
  float subY = peekPanelY + max(34, peekPanelH * 0.055);
  fill(236, 240, 248);
  stroke(160, 170, 185);
  strokeWeight(1);
  rect(peekPanelX, subY, peekPanelW, subH);

  useSansFont();
  fill(20);
  textAlign(CENTER, CENTER);
  if (peekMode == 1 && peekSpellIdx < spells.length) {
    Spell sp = spells[peekSpellIdx];
    WeekRow rw = sp.rows[peekRowIdx];
    int wkP = getWeekPresentHrs(activeStudent, rw);
    int wkCum = getWeekCumPresentHrs(activeStudent, peekSpellIdx, peekRowIdx);
    int wkCumExp = getWeekCumExpectedHrs(peekSpellIdx, peekRowIdx);
    String subStr = sp.shortName + " • WK-" + (peekRowIdx + 1)
                  + " (" + rw.expectedDays + " DAYS / " + rw.expectedHrs + " HRS) | "
                  + studentNames[activeStudent] + " P:" + wkP + "/" + rw.expectedHrs
                  + " | CUM:" + wkCum + "/" + wkCumExp;
    drawBoldText(subStr, peekPanelX + peekPanelW * 0.5, subY + subH * 0.5, peekPanelW - 16, max(9.5, peekPanelW * 0.021));
  } else if (peekMode == 2 && peekSpellIdx < spells.length) {
    Spell sp = spells[peekSpellIdx];
    int spP = getSpellPresentHrs(activeStudent, sp);
    int spA = sp.expectedHrs - spP;
    String subStr = sp.shortName + " • " + sp.expectedDays + " DAYS / " + sp.expectedHrs + " HRS"
                  + " | " + studentNames[activeStudent] + " P:" + spP + " A:" + spA
                  + " | CUM:" + sp.refCumDays + "D/" + sp.refCumHrs + "H";
    drawBoldText(subStr, peekPanelX + peekPanelW * 0.5, subY + subH * 0.5, peekPanelW - 16, max(9.5, peekPanelW * 0.021));
  }

  // Clipped body for register table
  clip((int)peekPanelX, (int)peekBodyY, (int)peekPanelW, (int)peekBodyH);
  pushMatrix();
  translate(0, -peekScrollY);
  if (peekMode == 1) {
    drawWeekRegisterPage(peekSpellIdx, peekRowIdx, blinkOn);
  } else {
    drawMonthRegisterPage(peekSpellIdx, blinkOn);
  }
  popMatrix();
  noClip();

  // Bottom controls
  useSansFont();
  pSwitchModeBtn.label = (peekMode == 1) ? "MONTH PEEK" : "WEEK PEEK";
  pAllPBtn.label = "ALL P (" + studentNames[activeStudent] + ")";
  pAllABtn.label = "ALL A (" + studentNames[activeStudent] + ")";
  pSliderBtn.label = "0-30 A SLIDER";

  drawPeekButton(pPrevBtn, color(55, 80, 120));
  drawPeekButton(pNextBtn, color(55, 80, 120));
  drawPeekButton(pSwitchModeBtn, COL_PRESENT_BLUE);
  drawPeekButton(pClosePeekBtn, color(165, 45, 45));
  drawPeekButton(pAllPBtn, color(18, 120, 65));
  drawPeekButton(pAllABtn, color(190, 40, 40));
  drawPeekButton(pSliderBtn, color(95, 65, 145));
}

void drawPeekButton(TouchButton b, int bg) {
  fill(bg);
  noStroke();
  rect(b.x, b.y, b.w, b.h, 6);
  fill(255);
  textAlign(CENTER, CENTER);
  useSansFont();
  drawBoldText(b.label, b.x + b.w * 0.5, b.y + b.h * 0.5, b.w - 8, max(9.0, b.h * 0.44));
}

// Week Register Page Peek: 17 Students x Week Days/Periods + Weekly & Cumulative Periods
void drawWeekRegisterPage(int sIdx, int rIdx, boolean blinkOn) {
  if (sIdx < 0 || sIdx >= spells.length) return;
  Spell sp = spells[sIdx];
  if (rIdx < 0 || rIdx >= sp.rows.length) return;
  WeekRow rw = sp.rows[rIdx];

  float x0 = peekPanelX + 8;
  float y0 = peekBodyY + 4;
  float totalW = peekPanelW - 16;

  float rnoW  = totalW * 0.065;
  float nameW = totalW * 0.255;
  float sum1W = totalW * 0.095; // THIS WEEK
  float sum2W = totalW * 0.105; // CUM TOTAL
  float daysTotalW = totalW - rnoW - nameW - sum1W - sum2W;
  float dayColW = daysTotalW / 6.0;

  float headH1 = max(26, peekPanelW * 0.055);
  float headH2 = max(20, peekPanelW * 0.042);
  float rowH   = max(30, min(42, (peekBodyH - headH1 - headH2 - 90) / (float)NUM_STUDENTS));

  float cx = x0;
  float cy = y0;

  // Header Row 1: R.NO | NAME OF THE STUDENT | 6 Day Dates | THIS WEEK | TOTAL PERIODS
  fill(232, 238, 246); stroke(0); strokeWeight(1);
  rect(cx, cy, rnoW, headH1 + headH2);
  fill(10); noStroke(); textAlign(CENTER, CENTER);
  useSansFont();
  drawBoldText("R.NO", cx + rnoW * 0.5, cy + (headH1 + headH2) * 0.5, rnoW - 4, 9);
  cx += rnoW;

  fill(232, 238, 246); stroke(0); strokeWeight(1);
  rect(cx, cy, nameW, headH1 + headH2);
  fill(10); noStroke(); textAlign(CENTER, CENTER);
  drawBoldText("NAME OF THE STUDENT", cx + nameW * 0.5, cy + (headH1 + headH2) * 0.5, nameW - 6, 9.5);
  cx += nameW;

  // Active day columns
  for (int c = 0; c < 6; c++) {
    DayCell dc = rw.cells[c];
    boolean isActive = (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT);
    fill(isActive ? (dc.type == TYPE_WORK_SAT ? color(255, 242, 212) : color(232, 244, 255)) : color(240, 236, 236));
    stroke(0); strokeWeight(1);
    rect(cx, cy, dayColW, headH1 + headH2);

    fill(isActive ? color(15, 35, 90) : color(130, 30, 30));
    noStroke(); textAlign(CENTER, CENTER);
    drawBoldText(dc.label, cx + dayColW * 0.5, cy + headH1 * 0.5, dayColW - 3, max(7.8, dayColW * 0.145));

    if (isActive) {
      fill(35);
      drawFittedText("PERIODS 1-8", cx + dayColW * 0.5, cy + headH1 + headH2 * 0.5, dayColW - 3, max(6.8, dayColW * 0.12));
    } else {
      fill(140, 40, 40);
      drawFittedText(dc.type == TYPE_HOLIDAY ? "HOLIDAY" : "----", cx + dayColW * 0.5, cy + headH1 + headH2 * 0.5, dayColW - 3, max(7.0, dayColW * 0.13));
    }
    cx += dayColW;
  }

  // Summary headers
  fill(224, 236, 255); stroke(0); strokeWeight(1);
  rect(cx, cy, sum1W, headH1 + headH2);
  fill(0, 48, 143); noStroke(); textAlign(CENTER, CENTER);
  drawBoldText("THIS WK", cx + sum1W * 0.5, cy + (headH1 + headH2) * 0.5, sum1W - 4, 8.5);
  cx += sum1W;

  fill(220, 245, 228); stroke(0); strokeWeight(1);
  rect(cx, cy, sum2W, headH1 + headH2);
  fill(10, 95, 40); noStroke(); textAlign(CENTER, CENTER);
  drawBoldText("CUM PERIODS", cx + sum2W * 0.5, cy + (headH1 + headH2) * 0.5, sum2W - 4, 8.5);

  cy += headH1 + headH2;

  // 17 Student Rows
  for (int st = 0; st < NUM_STUDENTS; st++) {
    boolean isCurStu = (st == activeStudent);
    boolean rowShade = (st % 2 == 0);

    cx = x0;
    fill(isCurStu ? color(218, 234, 255) : (rowShade ? color(255) : color(247, 249, 252)));
    stroke(60); strokeWeight(0.9);
    rect(cx, cy, rnoW, rowH);
    fill(isCurStu ? COL_PRESENT_BLUE : color(20));
    noStroke(); textAlign(CENTER, CENTER);
    drawBoldText((st + 1) + "", cx + rnoW * 0.5, cy + rowH * 0.5, rnoW - 4, max(8.5, rowH * 0.34));
    cx += rnoW;

    fill(isCurStu ? color(218, 234, 255) : (rowShade ? color(255) : color(247, 249, 252)));
    stroke(60); strokeWeight(0.9);
    rect(cx, cy, nameW, rowH);
    fill(isCurStu ? COL_PRESENT_BLUE : color(20));
    noStroke(); textAlign(LEFT, CENTER);
    drawBoldText(studentNames[st], cx + 5, cy + rowH * 0.5, nameW - 8, max(8.0, min(10.5, rowH * 0.34)));
    cx += nameW;

    // Day cells: 8 period squares (4x2) per active day
    for (int c = 0; c < 6; c++) {
      DayCell dc = rw.cells[c];
      boolean isActive = (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT);
      if (isActive) {
        boolean isP = dayPresent[st][dc.cumDayNum - 1];
        fill(isP ? color(232, 242, 255) : color(255, 224, 224));
        stroke(isP ? COL_PRESENT_BLUE : COL_ABSENT_RED);
        strokeWeight(1);
        rect(cx, cy, dayColW, rowH);

        // Draw 8 period boxes (4 x 2)
        float pad = 2.0;
        float gw = dayColW - pad * 2;
        float gh = rowH - pad * 2;
        float cw = gw / 4.0;
        float ch = gh / 2.0;
        for (int p = 0; p < 8; p++) {
          int pc = p % 4;
          int pr = p / 4;
          float px = cx + pad + pc * cw;
          float py = cy + pad + pr * ch;
          fill(isP ? COL_PRESENT_BLUE : COL_ABSENT_RED);
          noStroke();
          rect(px + 0.5, py + 0.5, cw - 1.2, ch - 1.2, 1.5);
        }
      } else {
        fill(240, 236, 236);
        stroke(120); strokeWeight(0.8);
        rect(cx, cy, dayColW, rowH);
        fill(140, 40, 40); noStroke(); textAlign(CENTER, CENTER);
        drawFittedText(dc.type == TYPE_HOLIDAY ? "HOL" : "----", cx + dayColW * 0.5, cy + rowH * 0.5, dayColW - 4, 8);
      }
      cx += dayColW;
    }

    // Weekly Present Hrs & Cum Hrs
    int wkP = getWeekPresentHrs(st, rw);
    int wkA = rw.expectedHrs - wkP;
    int cumP = getWeekCumPresentHrs(st, sIdx, rIdx);

    fill(wkA > 0 ? color(255, 226, 226) : color(228, 248, 234));
    stroke(60); strokeWeight(0.9);
    rect(cx, cy, sum1W, rowH);
    fill(wkA > 0 ? COL_ABSENT_RED : COL_PRESENT_BLUE);
    noStroke(); textAlign(CENTER, CENTER);
    drawBoldText(wkP + "/" + rw.expectedHrs, cx + sum1W * 0.5, cy + rowH * 0.5, sum1W - 4, max(8.5, rowH * 0.33));
    cx += sum1W;

    fill(230, 242, 252);
    stroke(60); strokeWeight(0.9);
    rect(cx, cy, sum2W, rowH);
    fill(12, 76, 44); noStroke(); textAlign(CENTER, CENTER);
    drawBoldText(cumP + "", cx + sum2W * 0.5, cy + rowH * 0.5, sum2W - 4, max(9.0, rowH * 0.34));

    cy += rowH;
  }

  // Bottom rows like physical register (ORDER OF PERIODS, NO. OF ABSENTEES, INITIAL OF STAFF)
  float footH = max(22, rowH * 0.72);
  String[] fLabels = { "ORDER OF PERIODS", "NO. OF ABSENTEES", "INITIAL OF THE STAFF" };
  for (int f = 0; f < 3; f++) {
    cx = x0;
    fill(235, 238, 244); stroke(0); strokeWeight(1);
    rect(cx, cy, rnoW + nameW, footH);
    fill(20); noStroke(); textAlign(RIGHT, CENTER);
    drawBoldText(fLabels[f], cx + rnoW + nameW - 4, cy + footH * 0.5, rnoW + nameW - 8, max(7.5, footH * 0.42));
    cx += rnoW + nameW;

    for (int c = 0; c < 6; c++) {
      DayCell dc = rw.cells[c];
      boolean isActive = (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT);
      fill(255); stroke(0); strokeWeight(0.8);
      rect(cx, cy, dayColW, footH);
      fill(40); noStroke(); textAlign(CENTER, CENTER);
      if (isActive) {
        if (f == 0) {
          drawFittedText("1 2 3 4 5 6 7 8", cx + dayColW * 0.5, cy + footH * 0.5, dayColW - 2, max(6.5, dayColW * 0.115));
        } else if (f == 1) {
          int absCount = 0;
          for (int st = 0; st < NUM_STUDENTS; st++) {
            if (!dayPresent[st][dc.cumDayNum - 1]) absCount++;
          }
          fill(absCount > 0 ? COL_ABSENT_RED : COL_PRESENT_BLUE);
          drawBoldText(absCount + "", cx + dayColW * 0.5, cy + footH * 0.5, dayColW - 4, 8.5);
        } else {
          fill(60);
          drawFittedText("STAFF", cx + dayColW * 0.5, cy + footH * 0.5, dayColW - 4, 7.0);
        }
      } else {
        drawFittedText("-", cx + dayColW * 0.5, cy + footH * 0.5, dayColW - 4, 8);
      }
      cx += dayColW;
    }

    fill(242, 246, 250); stroke(0); strokeWeight(0.8);
    rect(cx, cy, sum1W + sum2W, footH);
    fill(30); noStroke(); textAlign(CENTER, CENTER);
    if (f == 0) {
      String wkDates = rw.expectedDays + " Active Days";
      drawFittedText(wkDates, cx + (sum1W + sum2W) * 0.5, cy + footH * 0.5, sum1W + sum2W - 4, 8.5);
    } else if (f == 1) {
      int totAbsCell = getWeekAbsenteesCount(rw);
      fill(totAbsCell > 0 ? COL_ABSENT_RED : color(10, 90, 45));
      drawBoldText("ABS: " + totAbsCell, cx + (sum1W + sum2W) * 0.5, cy + footH * 0.5, sum1W + sum2W - 4, 8.5);
    } else {
      drawFittedText("HR / STAFF", cx + (sum1W + sum2W) * 0.5, cy + footH * 0.5, sum1W + sum2W - 4, 8);
    }
    cy += footH;
  }

  peekMaxScroll = max(0, (cy + 30) - (peekBodyY + peekBodyH));
  peekScrollY = constrain(peekScrollY, 0, peekMaxScroll);
}

// Month Register Page Peek: 17 Students x All Active Days in Month/Spell + Toggle & Week Jump
void drawMonthRegisterPage(int sIdx, boolean blinkOn) {
  if (sIdx < 0 || sIdx >= spells.length) return;
  Spell sp = spells[sIdx];

  float x0 = peekPanelX + 8;
  float y0 = peekBodyY + 4;
  float totalW = peekPanelW - 16;

  float rnoW  = totalW * 0.055;
  float nameW = totalW * 0.215;
  float sum1W = totalW * 0.11; // MONTH P
  float sum2W = totalW * 0.10; // CUM P
  float gridW = totalW - rnoW - nameW - sum1W - sum2W;

  int activeDays = sp.expectedDays;
  float dayColW = gridW / max(1, activeDays);

  float headH = max(28, peekPanelW * 0.056);
  float rowH  = max(28, min(42, (peekBodyH - headH - 100) / (float)NUM_STUDENTS));

  float cx = x0;
  float cy = y0;

  // Header
  fill(232, 238, 246); stroke(0); strokeWeight(1);
  rect(cx, cy, rnoW, headH);
  fill(10); noStroke(); textAlign(CENTER, CENTER);
  useSansFont();
  drawBoldText("NO", cx + rnoW * 0.5, cy + headH * 0.5, rnoW - 4, 8.5);
  cx += rnoW;

  fill(232, 238, 246); stroke(0); strokeWeight(1);
  rect(cx, cy, nameW, headH);
  fill(10); noStroke(); textAlign(CENTER, CENTER);
  drawBoldText("STUDENT NAME", cx + nameW * 0.5, cy + headH * 0.5, nameW - 6, 9);
  cx += nameW;

  // Each active day column header (e.g. 23, 24...)
  for (int r = 0; r < sp.rows.length; r++) {
    WeekRow rw = sp.rows[r];
    for (int c = 0; c < rw.cells.length; c++) {
      DayCell dc = rw.cells[c];
      if (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT) {
        fill(dc.type == TYPE_WORK_SAT ? color(255, 240, 200) : color(232, 244, 255));
        stroke(0); strokeWeight(0.8);
        rect(cx, cy, dayColW, headH);
        fill(15, 35, 90); noStroke(); textAlign(CENTER, CENTER);
        // Show day of month number
        String dShort = dc.label.substring(0, 2);
        drawBoldText(dShort, cx + dayColW * 0.5, cy + headH * 0.36, dayColW - 1, max(7.0, dayColW * 0.42));
        fill(dc.type == TYPE_WORK_SAT ? color(130, 65, 0) : color(20, 90, 48));
        drawFittedText((dc.type == TYPE_WORK_SAT ? "S" : "W"), cx + dayColW * 0.5, cy + headH * 0.76, dayColW - 1, max(6.5, dayColW * 0.34));
        cx += dayColW;
      }
    }
  }

  fill(224, 236, 255); stroke(0); strokeWeight(1);
  rect(cx, cy, sum1W, headH);
  fill(0, 48, 143); noStroke(); textAlign(CENTER, CENTER);
  drawBoldText("MONTH P", cx + sum1W * 0.5, cy + headH * 0.5, sum1W - 4, 8.5);
  cx += sum1W;

  fill(220, 245, 228); stroke(0); strokeWeight(1);
  rect(cx, cy, sum2W, headH);
  fill(10, 95, 40); noStroke(); textAlign(CENTER, CENTER);
  drawBoldText("CUM P", cx + sum2W * 0.5, cy + headH * 0.5, sum2W - 4, 8.5);

  cy += headH;

  // 17 Student Rows
  for (int st = 0; st < NUM_STUDENTS; st++) {
    boolean isCurStu = (st == activeStudent);
    boolean rowShade = (st % 2 == 0);

    cx = x0;
    fill(isCurStu ? color(218, 234, 255) : (rowShade ? color(255) : color(247, 249, 252)));
    stroke(60); strokeWeight(0.8);
    rect(cx, cy, rnoW, rowH);
    fill(isCurStu ? COL_PRESENT_BLUE : color(20));
    noStroke(); textAlign(CENTER, CENTER);
    drawBoldText((st + 1) + "", cx + rnoW * 0.5, cy + rowH * 0.5, rnoW - 4, max(8.0, rowH * 0.33));
    cx += rnoW;

    fill(isCurStu ? color(218, 234, 255) : (rowShade ? color(255) : color(247, 249, 252)));
    stroke(60); strokeWeight(0.8);
    rect(cx, cy, nameW, rowH);
    fill(isCurStu ? COL_PRESENT_BLUE : color(20));
    noStroke(); textAlign(LEFT, CENTER);
    drawBoldText(studentNames[st], cx + 4, cy + rowH * 0.5, nameW - 6, max(7.5, min(9.8, rowH * 0.33)));
    cx += nameW;

    // Each active day in the month: blue P or red A block
    for (int r = 0; r < sp.rows.length; r++) {
      WeekRow rw = sp.rows[r];
      for (int c = 0; c < rw.cells.length; c++) {
        DayCell dc = rw.cells[c];
        if (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT) {
          boolean isP = dayPresent[st][dc.cumDayNum - 1];
          fill(isP ? color(224, 240, 255) : color(255, 220, 220));
          stroke(isP ? COL_PRESENT_BLUE : COL_ABSENT_RED);
          strokeWeight(0.8);
          rect(cx, cy, dayColW, rowH);
          fill(isP ? COL_PRESENT_BLUE : COL_ABSENT_RED);
          noStroke(); textAlign(CENTER, CENTER);
          drawBoldText(isP ? "P" : "A", cx + dayColW * 0.5, cy + rowH * 0.5, dayColW - 1, max(7.5, dayColW * 0.48));
          cx += dayColW;
        }
      }
    }

    int spP = getSpellPresentHrs(st, sp);
    int spA = sp.expectedHrs - spP;
    int cumP = 0;
    for (int s = 0; s <= sIdx; s++) cumP += getSpellPresentHrs(st, spells[s]);

    fill(spA > 0 ? color(255, 226, 226) : color(228, 248, 234));
    stroke(60); strokeWeight(0.8);
    rect(cx, cy, sum1W, rowH);
    fill(spA > 0 ? COL_ABSENT_RED : COL_PRESENT_BLUE);
    noStroke(); textAlign(CENTER, CENTER);
    drawBoldText(spP + "/" + sp.expectedHrs, cx + sum1W * 0.5, cy + rowH * 0.5, sum1W - 4, max(8.0, rowH * 0.31));
    cx += sum1W;

    fill(230, 242, 252);
    stroke(60); strokeWeight(0.8);
    rect(cx, cy, sum2W, rowH);
    fill(12, 76, 44); noStroke(); textAlign(CENTER, CENTER);
    drawBoldText(cumP + "/" + sp.refCumHrs, cx + sum2W * 0.5, cy + rowH * 0.5, sum2W - 4, max(8.0, rowH * 0.31));

    cy += rowH;
  }

  // Footer summary matching circular totals
  float footH = max(28, rowH * 0.85);
  cx = x0;
  fill(235, 240, 248); stroke(0); strokeWeight(1);
  rect(cx, cy, rnoW + nameW, footH);
  fill(15); noStroke(); textAlign(LEFT, CENTER);
  drawBoldText("TOTAL WORKING DAYS (Month):", cx + 6, cy + footH * 0.5, rnoW + nameW - 10, 8.5);
  cx += rnoW + nameW;

  fill(255); stroke(0); strokeWeight(1);
  rect(cx, cy, gridW, footH);
  fill(10, 90, 45); noStroke(); textAlign(CENTER, CENTER);
  drawBoldText(sp.expectedDays + " DAYS  (" + sp.expectedHrs + " HRS)  |  CUM: " + sp.refCumDays + " DAYS / " + sp.refCumHrs + " HRS",
               cx + gridW * 0.5, cy + footH * 0.5, gridW - 8, 8.5);
  cx += gridW;

  fill(235, 248, 240); stroke(0); strokeWeight(1);
  rect(cx, cy, sum1W + sum2W, footH);
  fill(0, 48, 143); noStroke(); textAlign(CENTER, CENTER);
  drawBoldText("REF: " + sp.expectedDays + "D / " + sp.expectedHrs + "H", cx + (sum1W + sum2W) * 0.5, cy + footH * 0.5, sum1W + sum2W - 4, 8.5);

  cy += footH;
  peekMaxScroll = max(0, (cy + 30) - (peekBodyY + peekBodyH));
  peekScrollY = constrain(peekScrollY, 0, peekMaxScroll);
}

// ---------------- Rendering: "Start Editing?" Confirmation Gate ----------------
void drawConfirmEditModal() {
  useSansFont();

  noStroke();
  fill(0, 0, 0, 160);
  rect(0, 0, width, height);

  fill(255);
  stroke(25, 35, 52);
  strokeWeight(2);
  rect(modalX, modalY, modalW, modalH, 12);

  fill(26, 130, 82);
  noStroke();
  rect(modalX, modalY, modalW, modalH * 0.16, 12, 12, 0, 0);

  fill(255);
  textAlign(CENTER, CENTER);
  drawBoldText("START EDITING ATTENDANCE?", modalX + modalW * 0.5, modalY + modalH * 0.08, modalW - 24, max(14, modalW * 0.040));

  fill(35);
  drawBoldText("Currently all 17 students are counted as ALL PRESENT (100% P).",
               modalX + modalW * 0.5, modalY + modalH * 0.30, modalW - 36, max(11, modalW * 0.028));
  fill(80);
  drawFittedText("Absent (A) is always assigned as FULL 8 PERIODS per active day.",
                 modalX + modalW * 0.5, modalY + modalH * 0.40, modalW - 36, max(10, modalW * 0.025));
  drawFittedText("Tap START EDITING to tweak days, weeks, or months (0-30 A).",
                 modalX + modalW * 0.5, modalY + modalH * 0.49, modalW - 36, max(10, modalW * 0.025));

  drawModalButton(confirmStartBtn,  color(26, 130, 82), color(255));
  drawModalButton(confirmCancelBtn, color(110, 120, 135), color(255));
}

// ---------------- Rendering: Monthly Absent (A) Editor Modal (0-30 Days Cursor) ----------------
void drawMonthAbsentModal() {
  useSansFont();
  Spell sp = spells[modalSpellIdx];
  int maxActive = sp.expectedDays;
  int appliedA = constrain(monthAbsentCursor, 0, maxActive);
  int presentDays = maxActive - appliedA;

  noStroke();
  fill(0, 0, 0, 155);
  rect(0, 0, width, height);

  fill(255);
  stroke(25, 35, 52);
  strokeWeight(2);
  rect(modalX, modalY, modalW, modalH, 12);

  fill(COL_PRESENT_BLUE);
  noStroke();
  rect(modalX, modalY, modalW, modalH * 0.14, 12, 12, 0, 0);

  fill(255);
  textAlign(CENTER, CENTER);
  drawBoldText(studentNames[activeStudent] + "  •  " + sp.shortName + " (" + maxActive + " Active Days)",
               modalX + modalW * 0.5, modalY + modalH * 0.07, modalW - 24, max(13, modalW * 0.036));

  // Summary readout
  fill(COL_PRESENT_BLUE);
  drawBoldText("PRESENT: " + presentDays + " D (" + (presentDays * 8) + " Hrs)   |   ABSENT: " + appliedA + " D (" + (appliedA * 8) + " Hrs)",
               modalX + modalW * 0.5, modalY + modalH * 0.22, modalW - 24, max(11, modalW * 0.027));

  fill(90);
  drawFittedText("Absent Cursor (0 to 30 days — applies only to " + maxActive + " active working days)",
                 modalX + modalW * 0.5, modalY + modalH * 0.30, modalW - 24, max(9.5, modalW * 0.023));

  // Slider track (0..30 days)
  float ratio = monthAbsentCursor / (float)MAX_MONTH_A_CAP;
  fill(225, 230, 238);
  stroke(160);
  strokeWeight(1.2);
  rect(sliderX, sliderY, sliderW, sliderH, 10);

  // Active cap marker line on slider
  float capRatio = maxActive / (float)MAX_MONTH_A_CAP;
  float capX = sliderX + capRatio * sliderW;

  // Filled red bar up to applied absent cursor
  noStroke();
  fill(COL_ABSENT_RED);
  rect(sliderX, sliderY, ratio * sliderW, sliderH, 10);

  // Vertical dashed cap indicator for this month's active days
  stroke(20, 40, 80);
  strokeWeight(2);
  line(capX, sliderY - 4, capX, sliderY + sliderH + 4);

  // Slider knob
  float knobX = sliderX + ratio * sliderW;
  fill(255);
  stroke(COL_ABSENT_RED);
  strokeWeight(3);
  ellipse(knobX, sliderY + sliderH * 0.5, sliderH * 1.15, sliderH * 1.15);

  noStroke();
  fill(25);
  textAlign(CENTER, CENTER);
  drawBoldText(monthAbsentCursor + "", knobX, sliderY + sliderH * 0.52, sliderH, max(11, sliderH * 0.42));

  // Modal buttons
  drawModalButton(mMinusBtn,     color(85, 95, 115),  color(255));
  drawModalButton(mPlusBtn,      color(85, 95, 115),  color(255));
  drawModalButton(mAllPBtn,      COL_PRESENT_BLUE,    color(255));
  drawModalButton(mAllABtn,      COL_ABSENT_RED,      color(255));
  drawModalButton(mPrevMonthBtn, modalSpellIdx > 0 ? color(50, 70, 105) : color(175), color(255));
  drawModalButton(mNextMonthBtn, modalSpellIdx < spells.length - 1 ? color(50, 70, 105) : color(175), color(255));
  drawModalButton(mApplyBtn,     color(26, 130, 82),  color(255));
  drawModalButton(mCloseBtn,     color(70, 82, 102),  color(255));
}

// ---------------- Rendering: Weekly Absent (A) Editor Modal ----------------
void drawWeekAbsentModal() {
  useSansFont();
  Spell sp = spells[modalWeekSpellIdx];
  WeekRow rw = sp.rows[modalWeekRowIdx];

  noStroke();
  fill(0, 0, 0, 155);
  rect(0, 0, width, height);

  fill(255);
  stroke(25, 35, 52);
  strokeWeight(2);
  rect(modalX, modalY, modalW, modalH, 12);

  fill(COL_PRESENT_BLUE);
  noStroke();
  rect(modalX, modalY, modalW, modalH * 0.14, 12, 12, 0, 0);

  fill(255);
  textAlign(CENTER, CENTER);
  drawBoldText(studentNames[activeStudent] + "  •  " + sp.shortName + " WEEK-" + (modalWeekRowIdx + 1),
               modalX + modalW * 0.5, modalY + modalH * 0.07, modalW - 24, max(13, modalW * 0.036));

  fill(40);
  drawBoldText("Tap any active day to toggle FULL 8 PERIODS (P = Blue, A = Red)",
               modalX + modalW * 0.5, modalY + modalH * 0.19, modalW - 24, max(10, modalW * 0.025));

  for (int i = 0; i < 6; i++) {
    TouchButton b = wDayToggleBtns[i];
    DayCell dc = rw.cells[i];
    boolean isWork = (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT);
    if (!isWork) {
      fill(235);
      stroke(180);
      strokeWeight(1);
      rect(b.x, b.y, b.w, b.h, 8);
      fill(120); noStroke(); textAlign(CENTER, CENTER);
      drawFittedText(dc.label, b.x + b.w * 0.5, b.y + b.h * 0.5, b.w - 8, max(9, b.h * 0.22));
    } else {
      boolean isP = dayPresent[activeStudent][dc.cumDayNum - 1];
      fill(isP ? color(230, 240, 255) : color(255, 224, 224));
      stroke(isP ? COL_PRESENT_BLUE : COL_ABSENT_RED);
      strokeWeight(2);
      rect(b.x, b.y, b.w, b.h, 8);
      noStroke(); textAlign(CENTER, CENTER);
      fill(35);
      drawFittedText(dc.label, b.x + b.w * 0.5, b.y + b.h * 0.28, b.w - 8, max(8.5, b.h * 0.19));
      fill(isP ? COL_PRESENT_BLUE : COL_ABSENT_RED);
      drawBoldText(isP ? "8 P" : "8 A", b.x + b.w * 0.5, b.y + b.h * 0.66, b.w - 8, max(16, b.h * 0.42));
    }
  }

  drawModalButton(wAllPBtn,  COL_PRESENT_BLUE, color(255));
  drawModalButton(wAllABtn,  COL_ABSENT_RED,   color(255));
  drawModalButton(wCloseBtn, color(26, 130, 82), color(255));
}

void drawModalButton(TouchButton b, int bg, int fg) {
  fill(bg);
  noStroke();
  rect(b.x, b.y, b.w, b.h, 7);
  fill(fg);
  textAlign(CENTER, CENTER);
  drawBoldText(b.label, b.x + b.w * 0.5, b.y + b.h * 0.5, b.w - 8, max(9.5, b.h * 0.34));
}

// ---------------- Edit Gate Helper ----------------
void requestEdit(int actionType, int sIdx, int rIdx, DayCell dc) {
  if (editingUnlocked) {
    executeEditAction(actionType, sIdx, rIdx, dc);
  } else {
    pendingActionType = actionType;
    pendingSpellIdx = sIdx;
    pendingRowIdx = rIdx;
    pendingDayCell = dc;
    showConfirmEditModal = true;
    isPlaying = false;
  }
}

void executeEditAction(int actionType, int sIdx, int rIdx, DayCell dc) {
  if (actionType == 1) {
    // Open Monthly Absent Editor Modal
    modalSpellIdx = sIdx;
    monthAbsentCursor = getSpellAbsentDays(activeStudent, spells[modalSpellIdx]);
    showMonthModal = true;
    isPlaying = false;
  } else if (actionType == 2 && dc != null) {
    // Toggle full 8 periods for active day
    int idx = dc.cumDayNum - 1;
    dayPresent[activeStudent][idx] = !dayPresent[activeStudent][idx];
    boolean nowP = dayPresent[activeStudent][idx];
    statusMsg = dc.label + " (" + studentNames[activeStudent] + ") → " + (nowP ? "ALL 8 PERIODS P" : "ALL 8 PERIODS A");
  } else if (actionType == 3) {
    // Open Weekly Absent Editor Modal
    modalWeekSpellIdx = sIdx;
    modalWeekRowIdx = rIdx;
    showWeekModal = true;
    isPlaying = false;
  } else if (actionType == 4) {
    // Open Register Peek Page (1=Week, 2=Month)
    peekSpellIdx = sIdx;
    peekRowIdx = rIdx;
    peekMode = (rIdx >= 0) ? 1 : 2;
    peekScrollY = 0;
    showPeekModal = true;
    isPlaying = false;
  }
}

// ---------------- Touch & Pointer Input ----------------
void mousePressed() {
  pressX = mouseX;
  pressY = mouseY;
  startScrollY = scrollY;
  isDragging = true;
  dragMoved = false;

  if (showMonthModal) {
    if (mouseX >= sliderX && mouseX <= sliderX + sliderW &&
        mouseY >= sliderY - 20 && mouseY <= sliderY + sliderH + 20) {
      draggingSlider = true;
      updateSliderFromX(mouseX);
    }
  }
}

void mouseDragged() {
  if (!isDragging) return;
  if (showMonthModal && draggingSlider) {
    updateSliderFromX(mouseX);
    return;
  }
  if (anyModalOpen()) return;
  float dy = mouseY - pressY;
  float dx = mouseX - pressX;
  if (abs(dy) > 10 || abs(dx) > 10) dragMoved = true;
  if (dragMoved && pressY >= viewportY) {
    autoScroll = false;
    scrollY = constrain(startScrollY - dy, 0, maxScroll);
  }
}

void updateSliderFromX(float mx) {
  float t = constrain((mx - sliderX) / sliderW, 0, 1);
  monthAbsentCursor = round(t * MAX_MONTH_A_CAP);
}

void mouseReleased() {
  if (!isDragging) return;
  isDragging = false;
  if (draggingSlider) {
    draggingSlider = false;
    return;
  }
  if (dragMoved) return;

  if (showConfirmEditModal) {
    handleConfirmEditTap(mouseX, mouseY);
    return;
  }
  if (showMonthModal) {
    handleMonthModalTap(mouseX, mouseY);
    return;
  }
  if (showWeekModal) {
    handleWeekModalTap(mouseX, mouseY);
    return;
  }
  if (showPeekModal) {
    handlePeekModalTap(mouseX, mouseY);
    return;
  }

  if (mouseY < topBarH) {
    handleButtonTap(mouseX, mouseY);
    return;
  }

  float localY = mouseY - viewportY + scrollY;

  // 1. Click on 17-Student Semester Summary Table row
  float semDataStartY = semTableY + max(34, tableW * 0.046) + max(30, tableW * 0.042);
  if (mouseX >= tableX && mouseX <= tableX + tableW &&
      localY >= semDataStartY && localY < semDataStartY + NUM_STUDENTS * semRowH) {
    int stIdx = (int)((localY - semDataStartY) / semRowH);
    if (stIdx >= 0 && stIdx < NUM_STUDENTS) {
      activeStudent = stIdx;
      int totP = getStudentTotalPresentHrs(activeStudent);
      statusMsg = "SELECTED " + studentNames[activeStudent] + "  •  P: " + totP
                + "/640 HRS  |  A: " + (640 - totP) + " HRS (" + nf(totP * 100.0 / 640.0, 0, 1) + "%)";
      return;
    }
  }

  // 2. Click on Active Day, Weekly Work Hrs, or Monthly Totals
  for (int s = 0; s < spells.length; s++) {
    Spell sp = spells[s];

    // Click Spell Title or Monthly Footer -> Month Register Peek
    if ((localY >= sp.sectionY && localY <= sp.tableY &&
         mouseX >= tableX && mouseX <= tableX + tableW) ||
        (localY >= sp.footY1 && localY <= sp.footY2 + footRowH &&
         mouseX >= tableX && mouseX <= tableX + tableW)) {
      peekSpellIdx = s;
      peekRowIdx = 0;
      peekMode = 2; // MONTH PEEK
      peekScrollY = 0;
      showPeekModal = true;
      isPlaying = false;
      statusMsg = "PEEKING MONTH: " + sp.shortName;
      return;
    }

    for (int r = 0; r < sp.rows.length; r++) {
      WeekRow rw = sp.rows[r];

      // Weekly Work Hrs cell -> Week Register Peek Page
      if (mouseX >= rw.hrX && mouseX <= rw.hrX + rw.hrW &&
          localY >= rw.hrY && localY <= rw.hrY + rw.hrH) {
        peekSpellIdx = s;
        peekRowIdx = r;
        peekMode = 1; // WEEK PEEK
        peekScrollY = 0;
        showPeekModal = true;
        isPlaying = false;
        statusMsg = "PEEKING WEEK-" + (r + 1) + " (" + sp.shortName + ")";
        return;
      }

      // Active Day cell -> toggle full 8 periods (P <-> A) with edit gate
      for (int c = 0; c < rw.cells.length; c++) {
        DayCell dc = rw.cells[c];
        if (mouseX >= dc.x && mouseX <= dc.x + dc.w &&
            localY >= dc.y && localY <= dc.y + dc.h) {
          selectedCell = dc;
          selectedUntil = millis() + 3500;
          if (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT) {
            requestEdit(2, s, r, dc);
            return;
          } else if (dc.type == TYPE_HOLIDAY) {
            statusMsg = "HOLIDAY: " + dc.label + " (0 Working Hrs)";
            return;
          } else {
            statusMsg = "LEAVE: ---- (0 Working Hrs)";
            return;
          }
        }
      }
    }
  }
}

void handleConfirmEditTap(float px, float py) {
  if (confirmStartBtn.contains(px, py)) {
    editingUnlocked = true;
    showConfirmEditModal = false;
    statusMsg = "EDITING UNLOCKED • TAP DATE / PEEK TO EDIT";
    executeEditAction(pendingActionType, pendingSpellIdx, pendingRowIdx, pendingDayCell);
  } else if (confirmCancelBtn.contains(px, py) || px < modalX || px > modalX + modalW || py < modalY || py > modalY + modalH) {
    showConfirmEditModal = false;
    statusMsg = "EDITING CANCELLED • REMAINING ALL PRESENT";
  }
}

void handlePeekModalTap(float px, float py) {
  // Bottom control buttons
  if (pClosePeekBtn.contains(px, py)) {
    showPeekModal = false;
    statusMsg = "CLOSED REGISTER PEEK";
    return;
  }
  if (pPrevBtn.contains(px, py)) {
    if (peekMode == 1) {
      if (peekRowIdx > 0) peekRowIdx--;
      else if (peekSpellIdx > 0) { peekSpellIdx--; peekRowIdx = spells[peekSpellIdx].rows.length - 1; }
    } else {
      if (peekSpellIdx > 0) peekSpellIdx--;
    }
    peekScrollY = 0;
    statusMsg = "WEEK/MONTH PEEK • " + spells[peekSpellIdx].shortName;
    return;
  }
  if (pNextBtn.contains(px, py)) {
    if (peekMode == 1) {
      if (peekRowIdx < spells[peekSpellIdx].rows.length - 1) peekRowIdx++;
      else if (peekSpellIdx < spells.length - 1) { peekSpellIdx++; peekRowIdx = 0; }
    } else {
      if (peekSpellIdx < spells.length - 1) peekSpellIdx++;
    }
    peekScrollY = 0;
    statusMsg = "WEEK/MONTH PEEK • " + spells[peekSpellIdx].shortName;
    return;
  }
  if (pSwitchModeBtn.contains(px, py)) {
    peekMode = (peekMode == 1) ? 2 : 1;
    peekScrollY = 0;
    statusMsg = (peekMode == 1) ? "SWITCHED TO WEEK REGISTER PEEK" : "SWITCHED TO MONTH REGISTER PEEK";
    return;
  }
  if (pSliderBtn.contains(px, py)) {
    modalSpellIdx = peekSpellIdx;
    monthAbsentCursor = getSpellAbsentDays(activeStudent, spells[modalSpellIdx]);
    showPeekModal = false;
    showMonthModal = true;
    return;
  }

  // Toggle ALL P / ALL A in Peek
  if (pAllPBtn.contains(px, py) || pAllABtn.contains(px, py)) {
    if (!editingUnlocked) {
      pendingActionType = (pAllPBtn.contains(px, py)) ? 5 : 6; // 5=peek all P, 6=peek all A
      pendingSpellIdx = peekSpellIdx;
      pendingRowIdx = peekRowIdx;
      showConfirmEditModal = true;
      return;
    }
    boolean toP = pAllPBtn.contains(px, py);
    if (peekMode == 1) {
      WeekRow rw = spells[peekSpellIdx].rows[peekRowIdx];
      for (int c = 0; c < rw.cells.length; c++) {
        DayCell dc = rw.cells[c];
        if (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT) {
          dayPresent[activeStudent][dc.cumDayNum - 1] = toP;
        }
      }
      statusMsg = spells[peekSpellIdx].shortName + " WK-" + (peekRowIdx + 1) + " • " + (toP ? "ALL P" : "ALL A");
    } else {
      applyMonthAbsentDays(activeStudent, peekSpellIdx, toP ? 0 : spells[peekSpellIdx].expectedDays);
      statusMsg = spells[peekSpellIdx].shortName + " • " + (toP ? "ALL P" : "ALL A");
    }
    return;
  }

  // Tap inside body of Peek page
  if (py >= peekBodyY && py <= peekBodyY + peekBodyH) {
    float localBodyY = py - peekBodyY + peekScrollY;
    if (peekMode == 1) {
      // Week Register: toggle student-day cell or select student row
      Spell sp = spells[peekSpellIdx];
      WeekRow rw = sp.rows[peekRowIdx];
      float totalW = peekPanelW - 16;
      float rnoW  = totalW * 0.065;
      float nameW = totalW * 0.255;
      float sum1W = totalW * 0.095;
      float sum2W = totalW * 0.105;
      float dayColW = (totalW - rnoW - nameW - sum1W - sum2W) / 6.0;
      float headH1 = max(26, peekPanelW * 0.055);
      float headH2 = max(20, peekPanelW * 0.042);
      float rowH   = max(30, min(42, (peekBodyH - headH1 - headH2 - 90) / (float)NUM_STUDENTS));

      float yStart = peekBodyY + 4 + headH1 + headH2;
      if (localBodyY >= yStart && localBodyY < yStart + NUM_STUDENTS * rowH) {
        int stIdx = (int)((localBodyY - yStart) / rowH);
        activeStudent = constrain(stIdx, 0, NUM_STUDENTS - 1);
        float relX = px - (peekPanelX + 8 + rnoW + nameW);
        if (relX >= 0 && relX < dayColW * 6) {
          int cIdx = (int)(relX / dayColW);
          DayCell dc = rw.cells[cIdx];
          if (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT) {
            if (!editingUnlocked) {
              pendingActionType = 2;
              pendingSpellIdx = peekSpellIdx;
              pendingRowIdx = peekRowIdx;
              pendingDayCell = dc;
              showConfirmEditModal = true;
            } else {
              int idx = dc.cumDayNum - 1;
              dayPresent[activeStudent][idx] = !dayPresent[activeStudent][idx];
            }
          }
        }
      }
    } else {
      // Month Register: toggle student-day cell
      Spell sp = spells[peekSpellIdx];
      float totalW = peekPanelW - 16;
      float rnoW  = totalW * 0.055;
      float nameW = totalW * 0.215;
      float sum1W = totalW * 0.11;
      float sum2W = totalW * 0.10;
      float gridW = totalW - rnoW - nameW - sum1W - sum2W;
      float dayColW = gridW / max(1, sp.expectedDays);
      float headH = max(28, peekPanelW * 0.056);
      float rowH  = max(28, min(42, (peekBodyH - headH - 100) / (float)NUM_STUDENTS));

      float yStart = peekBodyY + 4 + headH;
      if (localBodyY >= yStart && localBodyY < yStart + NUM_STUDENTS * rowH) {
        int stIdx = (int)((localBodyY - yStart) / rowH);
        activeStudent = constrain(stIdx, 0, NUM_STUDENTS - 1);
        float relX = px - (peekPanelX + 8 + rnoW + nameW);
        if (relX >= 0 && relX < gridW) {
          int targetDayIdx = (int)(relX / dayColW);
          int seen = 0;
          for (int r = 0; r < sp.rows.length; r++) {
            WeekRow rw = sp.rows[r];
            for (int c = 0; c < rw.cells.length; c++) {
              DayCell dc = rw.cells[c];
              if (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT) {
                if (seen == targetDayIdx) {
                  if (!editingUnlocked) {
                    pendingActionType = 2;
                    pendingSpellIdx = peekSpellIdx;
                    pendingRowIdx = r;
                    pendingDayCell = dc;
                    showConfirmEditModal = true;
                  } else {
                    int idx = dc.cumDayNum - 1;
                    dayPresent[activeStudent][idx] = !dayPresent[activeStudent][idx];
                  }
                  return;
                }
                seen++;
              }
            }
          }
        }
      }
    }
  }
}

void handleMonthModalTap(float px, float py) {
  Spell sp = spells[modalSpellIdx];
  int maxActive = sp.expectedDays;

  if (mMinusBtn.contains(px, py)) {
    monthAbsentCursor = max(0, monthAbsentCursor - 1);
  } else if (mPlusBtn.contains(px, py)) {
    monthAbsentCursor = min(MAX_MONTH_A_CAP, monthAbsentCursor + 1);
  } else if (mAllPBtn.contains(px, py)) {
    monthAbsentCursor = 0;
    applyMonthAbsentDays(activeStudent, modalSpellIdx, 0);
  } else if (mAllABtn.contains(px, py)) {
    monthAbsentCursor = maxActive;
    applyMonthAbsentDays(activeStudent, modalSpellIdx, maxActive);
  } else if (mPrevMonthBtn.contains(px, py) && modalSpellIdx > 0) {
    applyMonthAbsentDays(activeStudent, modalSpellIdx, monthAbsentCursor);
    modalSpellIdx--;
    monthAbsentCursor = getSpellAbsentDays(activeStudent, spells[modalSpellIdx]);
  } else if (mNextMonthBtn.contains(px, py) && modalSpellIdx < spells.length - 1) {
    applyMonthAbsentDays(activeStudent, modalSpellIdx, monthAbsentCursor);
    modalSpellIdx++;
    monthAbsentCursor = getSpellAbsentDays(activeStudent, spells[modalSpellIdx]);
  } else if (mApplyBtn.contains(px, py)) {
    applyMonthAbsentDays(activeStudent, modalSpellIdx, monthAbsentCursor);
    int applied = min(monthAbsentCursor, maxActive);
    statusMsg = sp.shortName + " • APPLIED " + applied + " ABSENT DAYS (" + (applied * 8) + " A HRS)";
  } else if (mCloseBtn.contains(px, py) || px < modalX || px > modalX + modalW || py < modalY || py > modalY + modalH) {
    applyMonthAbsentDays(activeStudent, modalSpellIdx, monthAbsentCursor);
    showMonthModal = false;
    int totP = getStudentTotalPresentHrs(activeStudent);
    statusMsg = "SAVED " + sp.shortName + " • " + studentNames[activeStudent] + " P:" + totP + "/640  A:" + (640 - totP);
  }
}

void handleWeekModalTap(float px, float py) {
  Spell sp = spells[modalWeekSpellIdx];
  WeekRow rw = sp.rows[modalWeekRowIdx];

  for (int i = 0; i < 6; i++) {
    DayCell dc = rw.cells[i];
    if ((dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT) && wDayToggleBtns[i].contains(px, py)) {
      int idx = dc.cumDayNum - 1;
      dayPresent[activeStudent][idx] = !dayPresent[activeStudent][idx];
      return;
    }
  }
  if (wAllPBtn.contains(px, py)) {
    for (int i = 0; i < 6; i++) {
      DayCell dc = rw.cells[i];
      if (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT) dayPresent[activeStudent][dc.cumDayNum - 1] = true;
    }
  } else if (wAllABtn.contains(px, py)) {
    for (int i = 0; i < 6; i++) {
      DayCell dc = rw.cells[i];
      if (dc.type == TYPE_WORK || dc.type == TYPE_WORK_SAT) dayPresent[activeStudent][dc.cumDayNum - 1] = false;
    }
  } else if (wCloseBtn.contains(px, py) || px < modalX || px > modalX + modalW || py < modalY || py > modalY + modalH) {
    showWeekModal = false;
    int wkP = getWeekPresentHrs(activeStudent, rw);
    statusMsg = "SAVED " + sp.shortName + " WK-" + (modalWeekRowIdx + 1) + " • P:" + wkP + "/" + rw.expectedHrs + " HRS";
  }
}

void handleButtonTap(float px, float py) {
  if (buttons[0].contains(px, py)) {
    if (allDone) resetCounter(true);
    else { isPlaying = !isPlaying; lastStepTime = millis(); }
  } else if (buttons[1].contains(px, py)) {
    resetCounter(true);
  } else if (buttons[2].contains(px, py)) {
    blinkAll = !blinkAll;
  } else if (buttons[3].contains(px, py)) {
    speedMode = (speedMode + 1) % SPEED_LABELS.length;
    if (isPlaying && !allDone) nextDelay = min(nextDelay, WORK_DELAYS[speedMode]);
  } else if (buttons[4].contains(px, py)) {
    autoScroll = !autoScroll;
  } else if (buttons[5].contains(px, py)) {
    activeStudent = (activeStudent - 1 + NUM_STUDENTS) % NUM_STUDENTS;
    int totP = getStudentTotalPresentHrs(activeStudent);
    statusMsg = "SWITCHED TO " + studentNames[activeStudent] + " • P: " + totP + "/640 HRS (" + nf(totP * 100.0 / 640.0, 0, 1) + "%)";
  } else if (buttons[6].contains(px, py)) {
    activeStudent = (activeStudent + 1) % NUM_STUDENTS;
    int totP = getStudentTotalPresentHrs(activeStudent);
    statusMsg = "SWITCHED TO " + studentNames[activeStudent] + " • P: " + totP + "/640 HRS (" + nf(totP * 100.0 / 640.0, 0, 1) + "%)";
  } else if (buttons[7].contains(px, py)) {
    modalSpellIdx = 0;
    requestEdit(1, 0, 0, null);
  } else if (buttons[8].contains(px, py)) {
    autoScroll = false;
    scrollY = constrain(semTableY - 12, 0, maxScroll);
    statusMsg = "VIEWING SEMESTER SUMMARY — ALL 17 STUDENTS";
  }
}

// ---------------- Typography Helpers ----------------
void useSerifFont() {
  if (serifFont != null) textFont(serifFont);
}

void useSansFont() {
  if (sansFont != null) textFont(sansFont);
}

float fitTextSize(String s, float maxW, float baseSize) {
  float sz = max(5.0, baseSize);
  textSize(sz);
  float tw = textWidth(s);
  if (tw > maxW && tw > 0) sz = max(5.0, sz * (maxW / tw));
  return sz;
}

void drawFittedText(String s, float x, float y, float maxW, float baseSize) {
  float sz = fitTextSize(s, maxW, baseSize);
  textSize(sz);
  text(s, x, y);
}

void drawBoldText(String s, float x, float y, float maxW, float baseSize) {
  float sz = fitTextSize(s, maxW, baseSize);
  drawBoldTextRaw(s, x, y, sz);
}

void drawBoldTextRaw(String s, float x, float y, float sz) {
  textSize(sz);
  float off = max(0.55, sz * 0.032);
  text(s, x, y);
  text(s, x + off, y);
}
