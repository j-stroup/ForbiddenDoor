{$MODE TP}
unit GameTypes;

interface

uses
  Crt, SysUtils, md5, Town;

const
  SAVE_FILE = 'PLAYER.DAT';

  { Hard ceiling for any gold balance so LongInt math can never wrap }
  MAX_GOLD = 2000000000;

  { Daily bank interest is 5%, but never more than this many gold per level }
  MAX_INTEREST_PER_LEVEL = 200;

  { Players idle at any prompt this long are disconnected (milliseconds) }
  IDLE_TIMEOUT_MS = 300000;

  { Crypt portal state for the current day }
  CRYPT_UNROLLED = 0;
  CRYPT_SEALED   = 1;
  CRYPT_OPEN     = 2;
  CRYPT_USED     = 3;

  { Street ambushes (PvP) }
  AMBUSHES_PER_DAY = 2;   { Attacks a warrior may make each day }
  AWAKE_MINUTES    = 10;  { Saved this recently = still awake, can't be attacked }
  PVP_MIN_LEVEL    = 3;   { Nobody below this level attacks or is attacked }
  PVP_LEVEL_RANGE  = 3;   { May not attack anyone more levels below you than this }

  { Callings. 0 means not chosen yet. }
  CL_NONE    = 0;
  CL_FIGHTER = 1;
  CL_MAGE    = 2;
  CL_ROGUE   = 3;
  NR_CALLINGS = 3;
  FIGHTER_ARMOR_PCT = 125; { Fighters get this much use out of their armor }
  MAGE_SPELL_PCT    = 160; { Mage attack spells hit this much harder }
  ROGUE_CRIT_PCT    = 25;  { Chance a Rogue's weapon blow does double damage }
  ROGUE_GOLD_PCT    = 120; { Rogues pick forest corpses cleaner }
  MAGE_SIPHON_PCT   = 15;  { Of max MP a Mage draws back from each forest kill }

  { Infamy: evil deeds add up. At WANTED_AT the Sheriff posts a bounty and
    the outlaw can be hunted while asleep, even at the Inn. Infamy fades by
    one a day until then; once wanted, only capture or penance clears it. }
  WANTED_AT        = 10;
  MAX_INFAMY       = 99;
  DEED_POOR_BOX    = 2;   { Stealing from the chapel poor box }
  DEED_BULLY       = 3;   { Ambushing someone far below your level }
  DEED_ROLL_DRUNK  = 1;   { Robbing a passed-out drunk in the alleys }
  BOUNTY_PER_LEVEL = 300; { Paid by the Council, per outlaw level }
  BOUNTY_PER_DEED  = 100; { Paid by the Council, per point of infamy }
  BOUNTY_SEIZE_PCT = 25;  { Of the outlaw's vault, seized and added to the bounty }
  PENANCE_PER_DEED = 75;  { Gold per level to atone for one point at the chapel }

  { Most skills one warrior can have unlocked at once (keys 1-9, A-Z) }
  MAX_SKILL_KEYS = 35;

  { A monster MaxLevel meaning it never stops appearing }
  NO_LEVEL_CAP = 32767;

  { The Footbridge leads into the Shifting Wood from this level on }
  WOOD_MIN_LEVEL = 13;

  { North Ridge has this many places to search (at most 16, one bit each
    in NRSearched); the Ashen Keep appears
    once NR_KEEP_REVEAL of them have been searched }
  NR_PLACES      = 14;
  NR_KEEP_REVEAL = 8;

type
  TItem = record
    Name: string[25];
    StatBonus: Integer;
    Cost: LongInt;
  end;

  TSkill = record
    Name: string[25];
    MPCost: Integer;
    Power: Integer;
    MinLevel: Integer;
    IsHeal: Boolean;
    Calling: Byte;            { CL_NONE = every calling may use it }
  end;

  TCalling = record
    Name: string[10];
    Key: Char;
    StartHP, StartMP, StartStr: Integer;
    GainHP, GainMP, GainStr: Integer;   { Per level trained }
    Line1, Line2: string[78];
  end;

  TPlayer = record
    Name: string[30];
    Pin: string[32];          { Salted MD5 hash of the PIN, never the PIN itself }
    Level: Integer;
    XP: LongInt;
    HP, MaxHP: Integer;
    MP, MaxMP: Integer;
    Strength: Integer;
    Gold: LongInt;
    BankGold: LongInt;
    FightsLeft: Integer;
    TavernDone: Boolean;
    BridgeDone: Boolean;
    LastPlayDay: LongInt;
    WeaponIndex: Integer;
    ArmorIndex: Integer;
    { Daily limits that must survive a reconnect }
    SysOpDone: Boolean;
    ConfessDone: Boolean;
    IronDoorDone: Boolean;
    PoorBoxDone: Boolean;
    AlleyHeat: Integer;
    CryptState: Byte;
    { The Shifting Wood and North Ridge }
    WoodSeen: Boolean;        { Has been told the footbridge now leads into the Wood }
    LostInWood: Boolean;      { Died beyond the footbridge; done until tomorrow }
    NRVisits: Integer;        { Times this warrior has reached North Ridge }
    NRSearched: Word;         { Bit per North Ridge place already searched }
    WyrmWins: Integer;        { Times this warrior has bested the Ashen Wyrm }
    { Sleeping and street ambushes }
    AsleepAtInn: Boolean;     { Turned in at the Inn last time; safe from ambush }
    InnPaidDay: LongInt;      { Day a room was last paid for }
    LastActive: Double;       { When this record was last saved by its owner; 0 = logged off }
    AmbushesLeft: Integer;    { Street ambushes left today }
    AmbushedDay: LongInt;     { Day this warrior was last ambushed (once a day at most) }
    NightNews: string[78];    { What happened while they slept, shown on waking }
    Calling: Byte;            { CL_FIGHTER, CL_MAGE, CL_ROGUE; CL_NONE = not chosen }
    Infamy: Integer;          { Evil deeds; WANTED_AT or more puts a bounty on them }
    DrunkRolledDay: LongInt;  { Day this warrior last robbed a drunk in the alleys }
    SaveCount: LongInt;
  end;

  TMonster = record
    Name: string[30];
    HP: Integer;
    Attack: Integer;
    GoldReward: Integer;
    XPReward: Integer;
    MinLevel: Integer;        { Lowest warrior level that meets this creature }
    MaxLevel: Integer;        { Highest, or NO_LEVEL_CAP }
  end;

const
  { Skills with Calling CL_NONE are open to everyone; the rest belong to
    one calling. In a fight a warrior picks from the skills they have
    unlocked with keys 1-9 then A-Z, so up to MAX_SKILL_KEYS (35) of them. }

  { ======= BRYCE ========
    EDIT OR ADD SKILLS (SPELLS) BY COPYING THE FORMAT BELOW. 
    FOR MPCOST, POWER, MINLEVEL, ETC., USE YOUR BEST JUDGEMENT
    WE CAN ALWAYS TWEAK IT LATER. ISHEAL: NEEDS TO BE SET TO TRUE OR FALSE DEPENDING ON HEALING OR ATTACK SPELL
    ====================== }

  SKILLS: array[1..13] of TSkill = (
    (Name: 'Ember Spark';         MPCost: 5;  Power: 14;  MinLevel: 1;  IsHeal: False; Calling: CL_NONE),
    (Name: 'Mend Wounds';         MPCost: 8;  Power: 26;  MinLevel: 2;  IsHeal: True;  Calling: CL_NONE),
    (Name: 'Frost Lance';         MPCost: 12; Power: 34;  MinLevel: 4;  IsHeal: False; Calling: CL_NONE),
    (Name: 'Arcane Cleave';       MPCost: 18; Power: 52;  MinLevel: 6;  IsHeal: False; Calling: CL_NONE),
    (Name: 'Greater Restoration'; MPCost: 22; Power: 75;  MinLevel: 8;  IsHeal: True;  Calling: CL_NONE),
    (Name: 'Soul Rupture';        MPCost: 30; Power: 95;  MinLevel: 11; IsHeal: False; Calling: CL_NONE),
    (Name: 'Ashen Cataclysm';     MPCost: 45; Power: 155; MinLevel: 14; IsHeal: False; Calling: CL_NONE),
    { Fighter }
    (Name: 'Shield Bash';         MPCost: 6;  Power: 30;  MinLevel: 3;  IsHeal: False; Calling: CL_FIGHTER),
    (Name: 'Second Wind';         MPCost: 10; Power: 70;  MinLevel: 9;  IsHeal: True;  Calling: CL_FIGHTER),
    { Mage }
    (Name: 'Chain Lightning';     MPCost: 16; Power: 62;  MinLevel: 5;  IsHeal: False; Calling: CL_MAGE),
    (Name: 'Meteor Fall';         MPCost: 50; Power: 230; MinLevel: 16; IsHeal: False; Calling: CL_MAGE),
    { Rogue }
    (Name: 'Poisoned Blade';      MPCost: 8;  Power: 40;  MinLevel: 4;  IsHeal: False; Calling: CL_ROGUE),
    (Name: 'Shadowstrike';        MPCost: 24; Power: 125; MinLevel: 12; IsHeal: False; Calling: CL_ROGUE)
  );

  CALLINGS: array[1..NR_CALLINGS] of TCalling = (
    (Name: 'Fighter'; Key: 'F'; StartHP: 60; StartMP: 12; StartStr: 12;
     GainHP: 14; GainMP: 3; GainStr: 3;
     Line1: 'Tough and sturdy. Your armor stops 25% more damage.';
     Line2: 'Calling skills: Shield Bash, Second Wind.'),
    (Name: 'Mage'; Key: 'M'; StartHP: 45; StartMP: 34; StartStr: 8;
     GainHP: 12; GainMP: 12; GainStr: 2;
     Line1: 'Spells hit 60% harder, and each forest kill restores 15% of your MP.';
     Line2: 'Calling skills: Chain Lightning, Meteor Fall.'),
    (Name: 'Rogue'; Key: 'R'; StartHP: 50; StartMP: 20; StartStr: 10;
     GainHP: 12; GainMP: 6; GainStr: 3;
     Line1: '1 blow in 4 is a critical for double damage. 20% more forest gold.';
     Line2: 'One extra street ambush a day. Calling skills: Poisoned Blade, Shadowstrike.')
  );
  {==================================================================================}


    { ======= BRYCE ========
    EDIT OR ADD WEAPONS OR ARMOR BY COPYING THE FORMAT BELOW. 
    FOR STATBONUS, COST, USE YOUR BEST JUDGEMENT
    WE CAN ALWAYS TWEAK IT LATER 
    ====================== }

  WEAPONS: array[1..15] of TItem = (
    (Name: 'Rusty Dagger';          StatBonus: 2;   Cost: 0),
    (Name: 'Steel Fist';            StatBonus: 4;   Cost: 50),
    (Name: 'Iron Shortsword';       StatBonus: 6;   Cost: 110),
    (Name: 'Steel Broadsword';      StatBonus: 10;  Cost: 240),
    (Name: 'Ashen Greatsword';      StatBonus: 15;  Cost: 480),
    (Name: 'Heavy Claymore';        StatBonus: 21;  Cost: 850),
    (Name: 'Worm Man''s Mace';      StatBonus: 28;  Cost: 1400),
    (Name: 'Bloody Dagger of Cron'; StatBonus: 36;  Cost: 2200),
    (Name: 'Flail of Sorrow';       StatBonus: 46;  Cost: 3400),
    (Name: 'Runed Warhammer';       StatBonus: 58;  Cost: 5000),
    (Name: 'Cryptkeeper''s Scythe'; StatBonus: 72;  Cost: 7500),
    (Name: 'Starforged Halberd';    StatBonus: 88;  Cost: 11000),
    (Name: 'Wyrmfang Executioner';  StatBonus: 108; Cost: 16000),
    (Name: 'Abyssal Soulreaver';    StatBonus: 132; Cost: 23000),
    (Name: 'Blade of the First Sun';StatBonus: 160; Cost: 32000)
  );

  ARMORS: array[1..12] of TItem = (
    (Name: 'Tattered Tunic';        StatBonus: 0;  Cost: 0),
    (Name: 'Boiled Leather';        StatBonus: 2;  Cost: 55),
    (Name: 'Studded Brigandine';    StatBonus: 4;  Cost: 140),
    (Name: 'Chainmail Hauberk';     StatBonus: 7;  Cost: 320),
    (Name: 'Scale Mail';            StatBonus: 11; Cost: 650),
    (Name: 'Knight''s Plate';       StatBonus: 16; Cost: 1200),
    (Name: 'Blackened Steel Plate'; StatBonus: 22; Cost: 2100),
    (Name: 'Cryptwarden Aegis';     StatBonus: 29; Cost: 3500),
    (Name: 'Runed Mithril Coat';    StatBonus: 38; Cost: 5600),
    (Name: 'Wyrmscale Harness';     StatBonus: 48; Cost: 8800),
    (Name: 'Obsidian Bulwark';      StatBonus: 60; Cost: 13500),
    (Name: 'Aegis of South Ridge';  StatBonus: 75; Cost: 20000)
  );
  {======================================================================}


  { Forest creatures. A warrior meets any monster whose MinLevel..MaxLevel
    covers their level, so new creatures only need adding here (and the
    array size bumping). Overlapping ranges are fine and add variety.
    Use NO_LEVEL_CAP for creatures that should never stop appearing. }

  { ======= BRYCE ========
    EDIT OR ADD CREATURES BY COPYING THE FORMAT BELOW. 
    FOR HP, ATTACK, GOLDREWARD, ETC., USE YOUR BEST JUDGEMENT
    WE CAN ALWAYS TWEAK IT LATER 
    ====================== }

  MONSTERS: array[1..24] of TMonster = (
    { Tier 1: Levels 1-2 }
    (Name: 'Rabid Timber Wolf';             HP: 20;   Attack: 5;   GoldReward: 22;   XPReward: 24; MinLevel: 1; MaxLevel: 1),
    (Name: 'Bandit Cutthroat';              HP: 30;   Attack: 8;   GoldReward: 38;   XPReward: 38; MinLevel: 1; MaxLevel: 2),
    (Name: 'Hollow Knight';                 HP: 44;   Attack: 11;  GoldReward: 60;   XPReward: 58; MinLevel: 2; MaxLevel: 2),
    { Tier 2: Levels 3-4 }
    (Name: 'Ashen Wyrmling';                HP: 65;   Attack: 15;  GoldReward: 100;  XPReward: 95; MinLevel: 3; MaxLevel: 4),
    (Name: 'Mean Looking Bird';             HP: 88;   Attack: 19;  GoldReward: 140;  XPReward: 130; MinLevel: 3; MaxLevel: 4),
    (Name: 'Kyle';                          HP: 115;  Attack: 23;  GoldReward: 185;  XPReward: 170; MinLevel: 3; MaxLevel: 4),
    { Tier 3: Levels 5-6 }
    (Name: 'Toxic Bear Zombie';             HP: 150;  Attack: 28;  GoldReward: 245;  XPReward: 225; MinLevel: 5; MaxLevel: 6),
    (Name: 'Zebra Man';                     HP: 190;  Attack: 33;  GoldReward: 310;  XPReward: 285; MinLevel: 5; MaxLevel: 6),
    (Name: 'Really Big Squirrel';           HP: 235;  Attack: 39;  GoldReward: 385;  XPReward: 355; MinLevel: 5; MaxLevel: 6),
    { Tier 4: Levels 7-9 }
    (Name: 'Evil Shadow Demon';             HP: 290;  Attack: 46;  GoldReward: 480;  XPReward: 440; MinLevel: 7; MaxLevel: 9),
    (Name: 'Ghost Goat';                    HP: 350;  Attack: 53;  GoldReward: 580;  XPReward: 530; MinLevel: 7; MaxLevel: 9),
    (Name: '10k Crows in a Trenchcoat';     HP: 420;  Attack: 60;  GoldReward: 690;  XPReward: 635; MinLevel: 7; MaxLevel: 9),
    { Tier 5: Levels 10-12 }
    (Name: 'A Guy with 6 Arms, Named Greg'; HP: 510;  Attack: 69;  GoldReward: 820;  XPReward: 760; MinLevel: 10; MaxLevel: 12),
    (Name: 'Drunken Redneck';               HP: 610;  Attack: 78;  GoldReward: 960;  XPReward: 895; MinLevel: 10; MaxLevel: 12),
    (Name: 'Boar God';                      HP: 725;  Attack: 88;  GoldReward: 1140; XPReward: 1060; MinLevel: 10; MaxLevel: 12),
    { Tier 6: Levels 13-15 }
    (Name: 'Ironclad Juggernaut';           HP: 860;  Attack: 99;  GoldReward: 1350; XPReward: 1260; MinLevel: 13; MaxLevel: 15),
    (Name: 'Bog Witch of Ashtabula';        HP: 1010; Attack: 110; GoldReward: 1600; XPReward: 1490; MinLevel: 13; MaxLevel: 15),
    (Name: 'Skeletal Colossus';             HP: 1180; Attack: 122; GoldReward: 1880; XPReward: 1750; MinLevel: 13; MaxLevel: 15),
    { Tier 7: Levels 16-18 }
    (Name: 'Clockwork Abomination';         HP: 1370; Attack: 135; GoldReward: 2200; XPReward: 2060; MinLevel: 16; MaxLevel: 18),
    (Name: 'Abyssal Leviathan';             HP: 1580; Attack: 149; GoldReward: 2580; XPReward: 2420; MinLevel: 16; MaxLevel: 18),
    (Name: 'Pale Rider of the Ridge';       HP: 1820; Attack: 164; GoldReward: 3000; XPReward: 2840; MinLevel: 16; MaxLevel: 18),
    { Tier 8: Level 19+ }
    (Name: 'Eldritch Forest Warden';        HP: 2090; Attack: 180; GoldReward: 3500; XPReward: 3340; MinLevel: 19; MaxLevel: NO_LEVEL_CAP),
    (Name: 'Dread Sovereign';               HP: 2400; Attack: 198; GoldReward: 4100; XPReward: 3920; MinLevel: 19; MaxLevel: NO_LEVEL_CAP),
    (Name: 'The Ancient Ashen Wyrm';        HP: 2800; Attack: 218; GoldReward: 5200; XPReward: 4800; MinLevel: 19; MaxLevel: NO_LEVEL_CAP)
  );
  {======================================================================}

function GetKey: Char;
function ReadInput(MaxLen: Integer; Masked: Boolean): string;
function ReadNumber(MaxDigits: Integer; var Value: LongInt): Boolean;
function PadRight(const S: string; Width: Integer): string;
procedure AddGold(var Balance: LongInt; Delta: LongInt);
procedure Pause;
function XPForNextLevel(CurrentLevel: Integer): LongInt;
procedure SavePlayer(const P: TPlayer);
procedure SavePlayerAsleep(var P: TPlayer; AtInn: Boolean);
function IsAwake(const R: TPlayer): Boolean;
function SameName(const A, B: string): Boolean;
function PlayerCount: LongInt;
function ReadPlayerAt(Index: LongInt; var R: TPlayer): Boolean;
function WriteSleeperAt(Index: LongInt; const Seen, Updated: TPlayer): Boolean;
function LoginPlayer(var P: TPlayer): Boolean;
procedure CheckDailyReset(var P: TPlayer);
procedure ShowStats(const P: TPlayer);
procedure ShowLeaderboard(const CurrentPlayerName: string);
function CastCombatSkill(var P: TPlayer; const EnemyName: string; var EnemyHP: LongInt): Boolean;
function PickMonster(Level: Integer): TMonster;
function IsChampion(const P: TPlayer): Boolean;

{ Callings and the shared combat rules every fight uses }
function CallingName(C: Byte): string;
procedure ChooseCalling(var P: TPlayer; NewChar: Boolean);
procedure LevelUpGains(const P: TPlayer; var HP, MP, Str: Integer);
function DailyAmbushes(const P: TPlayer): Integer;
function SkillUsable(const P: TPlayer; i: Integer): Boolean;
function SkillEffect(const P: TPlayer; i: Integer): LongInt;
function WeaponDamage(const P: TPlayer; var Crit: Boolean): LongInt;
function ArmorValue(const P: TPlayer): LongInt;

{ Infamy and bounties }
function IsWanted(const R: TPlayer): Boolean;
function BountyFor(const R: TPlayer): LongInt;
function SeizedFor(const R: TPlayer): LongInt;
procedure AddInfamy(var P: TPlayer; Points: Integer);

implementation

var
  { Private to GameTypes: tracks which slot in PLAYER.DAT belongs to this session }
  CurrentPlayerIndex: LongInt;
  { SaveCount we expect to find on disk; a mismatch means another node saved }
  SessionSaveCount: LongInt;

{ Waits for one key. Disconnects after IDLE_TIMEOUT_MS of silence.
  Extended keys (arrows, F-keys) come back as #0; stray line feeds are ignored. }
function GetKey: Char;
var
  Waited: LongInt;
  Ch: Char;
begin
  repeat
    Waited := 0;
    while not KeyPressed do
    begin
      Delay(50);
      Inc(Waited, 50);
      if Waited >= IDLE_TIMEOUT_MS then
      begin
        WriteLn;
        TextColor(LightRed);
        WriteLn('You doze off on your feet. The town watch carts you home. (Idle disconnect)');
        TextColor(LightGray);
        Halt;
      end;
    end;

    Ch := ReadKey;
    if Ch = #0 then
    begin
      ReadKey; { Discard the scan code of an extended key }
      Ch := #0;
    end;
  until Ch <> #10;

  GetKey := Ch;
end;

{ Line input that only accepts printable ASCII, so nobody can inject
  ANSI escape codes into names, PINs, or the rumor wall. }
function ReadInput(MaxLen: Integer; Masked: Boolean): string;
var
  S: string;
  Ch: Char;
begin
  S := '';
  repeat
    Ch := GetKey;
    if (Ch = #8) or (Ch = #127) then
    begin
      if Length(S) > 0 then
      begin
        Delete(S, Length(S), 1);
        Write(#8' '#8);
      end;
    end
    else if (Ch >= ' ') and (Ch <= '~') and (Length(S) < MaxLen) then
    begin
      S := S + Ch;
      if Masked then
        Write('*')
      else
        Write(Ch);
    end;
  until Ch = #13;
  WriteLn;
  ReadInput := S;
end;

{ Reads a whole number; returns False for blank or non-numeric input.
  Keep MaxDigits at 9 or less so the value always fits in a LongInt. }
function ReadNumber(MaxDigits: Integer; var Value: LongInt): Boolean;
var
  S: string;
  Code: Integer;
begin
  S := Trim(ReadInput(MaxDigits, False));
  Value := 0;
  Code := 1;
  if S <> '' then
    Val(S, Value, Code);
  ReadNumber := (S <> '') and (Code = 0);
end;

{ Pads a string on the right with spaces (or truncates it) to an exact width }
function PadRight(const S: string; Width: Integer): string;
var
  Res: string;
begin
  Res := S;
  while Length(Res) < Width do
    Res := Res + ' ';
  if Length(Res) > Width then
    Res := Copy(Res, 1, Width);
  PadRight := Res;
end;

{ Adds (or subtracts) gold while keeping the balance between 0 and MAX_GOLD }
procedure AddGold(var Balance: LongInt; Delta: LongInt);
begin
  if (Delta > 0) and (Balance > MAX_GOLD - Delta) then
    Balance := MAX_GOLD
  else
    Balance := Balance + Delta;
  if Balance < 0 then
    Balance := 0;
end;

procedure Pause;
begin
  WriteLn;
  TextColor(DarkGray);
  Write('[Press any key to continue]');
  TextColor(LightGray);
  GetKey;
end;

function XPForNextLevel(CurrentLevel: Integer): LongInt;
begin
  { Steeper progression: Lvl 1->185, Lvl 2->540, Lvl 5->2825, Lvl 10->10400 }
  XPForNextLevel := (LongInt(CurrentLevel) * CurrentLevel * 95) + (LongInt(CurrentLevel) * 90);
end;

{ Salted hash so PLAYER.DAT never holds a readable PIN }
function HashPin(const PlayerName, PinText: string): string;
begin
  HashPin := MD5Print(MD5String(UpperCase(Trim(PlayerName)) + ':' + PinText));
end;

{ Overwrites ONLY this player's specific record slot in PLAYER.DAT.
  If another node saved this warrior since we last did, this session is
  stale, so we disconnect instead of overwriting the newer progress. }
procedure WriteOwnRecord(const P: TPlayer; Stamp: Double);
var
  F: file of TPlayer;
  OnDisk, ToWrite: TPlayer;
  Retries: Integer;
  Opened, ReadOK: Boolean;
begin
  if CurrentPlayerIndex < 0 then
    Exit;

  Assign(F, SAVE_FILE);
  Retries := 0;
  Opened := False;

  { Retry briefly if another concurrent player has PLAYER.DAT locked }
  repeat
    {$I-} Reset(F); {$I+}
    if IOResult = 0 then
      Opened := True
    else
    begin
      Inc(Retries);
      Delay(25);
    end;
  until Opened or (Retries >= 20);

  if not Opened then
  begin
    TextColor(LightRed);
    WriteLn('*** WARNING: Your progress could not be saved (PLAYER.DAT is busy). ***');
    TextColor(LightGray);
    Exit;
  end;

  {$I-}
  Seek(F, CurrentPlayerIndex);
  Read(F, OnDisk);
  {$I+}
  ReadOK := IOResult = 0;

  if (not ReadOK) or (OnDisk.SaveCount <> SessionSaveCount) or
     (UpperCase(Trim(OnDisk.Name)) <> UpperCase(Trim(P.Name))) then
  begin
    Close(F);
    WriteLn;
    TextColor(LightRed);
    WriteLn('*** This warrior is active on another node. This session has ended. ***');
    TextColor(LightGray);
    Halt;
  end;

  ToWrite := P;
  Inc(SessionSaveCount);
  ToWrite.SaveCount := SessionSaveCount;
  ToWrite.LastActive := Stamp;

  Seek(F, CurrentPlayerIndex);
  Write(F, ToWrite);
  Close(F);
end;

procedure SavePlayer(const P: TPlayer);
begin
  WriteOwnRecord(P, Now);
end;

{ Logs the warrior off: at the Inn (safe) or in the street (fair game) }
procedure SavePlayerAsleep(var P: TPlayer; AtInn: Boolean);
begin
  P.AsleepAtInn := AtInn;
  WriteOwnRecord(P, 0);
end;

{ True while the record's owner is (or very recently was) playing }
function IsAwake(const R: TPlayer): Boolean;
begin
  IsAwake := (R.LastActive > 0) and ((Now - R.LastActive) * 1440 < AWAKE_MINUTES);
end;

function SameName(const A, B: string): Boolean;
begin
  SameName := UpperCase(Trim(A)) = UpperCase(Trim(B));
end;

function PlayerCount: LongInt;
var
  F: file of TPlayer;
begin
  PlayerCount := 0;
  Assign(F, SAVE_FILE);
  {$I-} Reset(F); {$I+}
  if IOResult <> 0 then
    Exit;
  PlayerCount := FileSize(F);
  Close(F);
end;

function ReadPlayerAt(Index: LongInt; var R: TPlayer): Boolean;
var
  F: file of TPlayer;
begin
  ReadPlayerAt := False;
  Assign(F, SAVE_FILE);
  {$I-} Reset(F); {$I+}
  if IOResult <> 0 then
    Exit;
  if (Index >= 0) and (Index < FileSize(F)) then
  begin
    {$I-}
    Seek(F, Index);
    Read(F, R);
    {$I+}
    ReadPlayerAt := IOResult = 0;
  end;
  Close(F);
end;

{ Writes another warrior's record (an ambush result). Only succeeds if the
  record is exactly as we last saw it and its owner is still asleep, so a
  warrior who logs in mid-ambush never has their session clobbered. }
function WriteSleeperAt(Index: LongInt; const Seen, Updated: TPlayer): Boolean;
var
  F: file of TPlayer;
  OnDisk, ToWrite: TPlayer;
  Retries: Integer;
  Opened: Boolean;
begin
  WriteSleeperAt := False;
  if Index = CurrentPlayerIndex then
    Exit;

  Assign(F, SAVE_FILE);
  Retries := 0;
  repeat
    {$I-} Reset(F); {$I+}
    Opened := IOResult = 0;
    if not Opened then
    begin
      Inc(Retries);
      Delay(25);
    end;
  until Opened or (Retries >= 20);
  if not Opened then
    Exit;

  {$I-}
  Seek(F, Index);
  Read(F, OnDisk);
  {$I+}
  if (IOResult = 0) and (OnDisk.SaveCount = Seen.SaveCount) and
     SameName(OnDisk.Name, Seen.Name) and (not IsAwake(OnDisk)) then
  begin
    ToWrite := Updated;
    ToWrite.SaveCount := OnDisk.SaveCount + 1;
    ToWrite.LastActive := OnDisk.LastActive;
    Seek(F, Index);
    Write(F, ToWrite);
    WriteSleeperAt := True;
  end;
  Close(F);
end;

{ Searches PLAYER.DAT by Name; returns record index (0..N-1) or -1 if not found }
function FindPlayerByName(const SearchName: string; var FoundRec: TPlayer): LongInt;
var
  F: file of TPlayer;
  TempRec: TPlayer;
  i: LongInt;
begin
  FindPlayerByName := -1;
  Assign(F, SAVE_FILE);
  {$I-} Reset(F); {$I+}
  if IOResult <> 0 then
    Exit;

  for i := 0 to FileSize(F) - 1 do
  begin
    Seek(F, i);
    Read(F, TempRec);
    if UpperCase(Trim(TempRec.Name)) = UpperCase(Trim(SearchName)) then
    begin
      FoundRec := TempRec;
      FindPlayerByName := i;
      Break;
    end;
  end;

  Close(F);
end;

{ Checks if the real-world calendar date has changed since last reset }
procedure CheckDailyReset(var P: TPlayer);
var
  Today, Interest: LongInt;
begin
  Today := Trunc(Date);

  { <> rather than > so a server clock moved backwards cannot freeze resets }
  if Today <> P.LastPlayDay then
  begin
    P.LastPlayDay := Today;
    if TodayCondition = cdStorm then
      P.FightsLeft := 4
    else
      P.FightsLeft := 5;
    P.TavernDone := False;
    P.BridgeDone := False;
    P.SysOpDone := False;
    P.ConfessDone := False;
    P.IronDoorDone := False;
    P.PoorBoxDone := False;
    P.AlleyHeat := 0;
    P.CryptState := CRYPT_UNROLLED;
    P.LostInWood := False;
    P.AmbushesLeft := DailyAmbushes(P);
    { Old sins fade, but a posted bounty does not }
    if (P.Infamy > 0) and (not IsWanted(P)) then
      Dec(P.Infamy);

    { 5% daily interest, capped per level so balances cannot snowball }
    Interest := P.BankGold div 20;
    if (P.BankGold > 0) and (Interest = 0) then
      Interest := 1;
    if Interest > MAX_INTEREST_PER_LEVEL * LongInt(P.Level) then
      Interest := MAX_INTEREST_PER_LEVEL * LongInt(P.Level);
    AddGold(P.BankGold, Interest);

    SavePlayer(P);

    ClrScr;
    TextColor(Yellow);
    WriteLn('===========================================================');
    WriteLn('             A NEW DAWN BREAKS OVER SOUTH RIDGE            ');
    WriteLn('===========================================================');
    TextColor(LightGreen);
    WriteLn('Your daily forest fights (', P.FightsLeft, '), Tavern Pit, Creek Footbridge,');
    WriteLn('crypt, chapel, and back alleys have all been reset!');
    if Interest > 0 then
      WriteLn('Your bank vault earned ', Interest, ' gold in overnight interest (Balance: ', P.BankGold, ').');
    WriteLn;
    TextColor(LightCyan);
    WriteLn('Today in South Ridge: ', ConditionName(TodayCondition));
    PrintConditionDetails(TodayCondition);
    TextColor(LightGray);
    Pause;
  end;
end;

{ What a brand-new warrior sees before anything else. Lines are paced so
  the scene has a moment to land. }
procedure OpeningStory;
const
  BEAT = 900; { Milliseconds between paragraphs }
begin
  ClrScr;
  WriteLn;
  TextColor(DarkGray);
  WriteLn('  . . .');
  Delay(BEAT);
  WriteLn;
  TextColor(LightGray);
  WriteLn('  You awake, disoriented. Cold earth under your back. Grey sky. Ash in the air.');
  Delay(BEAT);
  WriteLn;
  WriteLn('  In your hand is a rusty dagger. It''s dull, and...');
  Delay(BEAT div 2);
  TextColor(LightRed);
  WriteLn('  is that blood on the blade?');
  TextColor(LightGray);
  Delay(BEAT);
  WriteLn;
  WriteLn('  You don''t remember how you got here. You don''t remember whose blood it is.');
  Delay(BEAT);
  WriteLn;
  WriteLn('  You check your pockets and find 60 pieces of gold. It isn''t much,');
  WriteLn('  but it might get you an ale and a room for the night at the village');
  WriteLn('  up ahead.');
  Delay(BEAT);
  WriteLn;
  TextColor(DarkGray);
  WriteLn('  Through the mist, a handful of lights. A sign, half rotted:');
  TextColor(Yellow);
  WriteLn;
  WriteLn('                         SOUTH RIDGE');
  TextColor(LightGray);
  WriteLn;
  Pause;
end;

{ Appends a brand-new player record to the end of PLAYER.DAT.
  Returns False if the save file could not be opened safely. }
function CreateNewCharacter(var P: TPlayer; const ChosenName: string): Boolean;
var
  F: file of TPlayer;
  NewPin: string;
  Existing: TPlayer;
  Retries: Integer;
  Opened: Boolean;
begin
  CreateNewCharacter := False;
  WriteLn;
  TextColor(DarkGray);
  WriteLn('(Tip: Pick a simple game PIN - never reuse a real password over Telnet.)');
  TextColor(Yellow);
  repeat
    Write('Create a PIN for ', ChosenName, ' (4-16 chars): ');
    TextColor(White);
    NewPin := Trim(ReadInput(16, True));
    TextColor(Yellow);
  until Length(NewPin) >= 4;
  TextColor(LightGray);

  { Someone may have claimed the name while we were typing the PIN }
  if FindPlayerByName(ChosenName, Existing) >= 0 then
  begin
    TextColor(LightRed);
    WriteLn('Another warrior just claimed the name "', ChosenName, '". Pick another.');
    TextColor(LightGray);
    Pause;
    Exit;
  end;

  FillChar(P, SizeOf(P), 0);
  P.Name := ChosenName;
  P.Pin := HashPin(ChosenName, NewPin);
  P.Level := 1;
  P.XP := 0;
  P.MaxHP := 50;
  P.HP := 50;
  P.MaxMP := 20;
  P.MP := 20;
  P.Strength := 10;
  P.Gold := 60;
  P.BankGold := 0;
  if TodayCondition = cdStorm then
    P.FightsLeft := 4
  else
    P.FightsLeft := 5;
  P.TavernDone := False;
  P.BridgeDone := False;
  P.LastPlayDay := Trunc(Date);
  P.WeaponIndex := 1;
  P.ArmorIndex := 1;
  P.CryptState := CRYPT_UNROLLED;
  P.LastActive := Now;
  P.SaveCount := 0;
  OpeningStory;
  ChooseCalling(P, True);
  P.AmbushesLeft := DailyAmbushes(P);

  Assign(F, SAVE_FILE);

  { Only create a fresh file when none exists; never truncate a busy one }
  if not FileExists(SAVE_FILE) then
  begin
    {$I-} Rewrite(F); {$I+}
    Opened := IOResult = 0;
  end
  else
  begin
    Retries := 0;
    repeat
      {$I-} Reset(F); {$I+}
      Opened := IOResult = 0;
      if not Opened then
      begin
        Inc(Retries);
        Delay(25);
      end;
    until Opened or (Retries >= 20);
  end;

  if not Opened then
  begin
    TextColor(LightRed);
    WriteLn('The town registry is busy. Please try again in a moment.');
    TextColor(LightGray);
    Pause;
    Exit;
  end;

  CurrentPlayerIndex := FileSize(F);
  SessionSaveCount := 0;
  Seek(F, CurrentPlayerIndex);
  Write(F, P);
  Close(F);
  CreateNewCharacter := True;
  PostNews('A stranger named ' + ChosenName + ' wandered into South Ridge.');
end;

{ True when A should be listed above B in the rankings }
function RanksAbove(const A, B: TPlayer): Boolean;
begin
  RanksAbove := (A.Level > B.Level) or ((A.Level = B.Level) and (A.XP > B.XP));
end;

{ Shared helper used by both the Login Screen (top 5) and Town Hall of Fame (top 15).
  Streams every record and keeps only the top rows, so any number of players works. }
procedure PrintTopRankings(MaxRows: Integer; const HighlightName: string);
const
  MAX_SHOWN = 15;
var
  F: file of TPlayer;
  Top: array[1..MAX_SHOWN] of TPlayer;
  Rec: TPlayer;
  Count, i, Slot: Integer;
  WeaponName, Champ, Shown: string;
begin
  if MaxRows > MAX_SHOWN then
    MaxRows := MAX_SHOWN;

  Assign(F, SAVE_FILE);
  {$I-} Reset(F); {$I+}
  if IOResult <> 0 then
  begin
    TextColor(DarkGray);
    WriteLn('  (No champions yet - claim the throne!)');
    TextColor(LightGray);
    Exit;
  end;

  Count := 0;
  while not Eof(F) do
  begin
    Read(F, Rec);
    Slot := Count + 1;
    while (Slot > 1) and RanksAbove(Rec, Top[Slot - 1]) do
      Dec(Slot);
    if Slot <= MaxRows then
    begin
      if Count < MaxRows then
        Inc(Count);
      for i := Count downto Slot + 1 do
        Top[i] := Top[i - 1];
      Top[Slot] := Rec;
    end;
  end;
  Close(F);

  if Count = 0 then
  begin
    TextColor(DarkGray);
    WriteLn('  (No champions yet - claim the throne!)');
    TextColor(LightGray);
    Exit;
  end;

  Champ := GetChampion;
  if Champ <> '' then
  begin
    TextColor(Yellow);
    WriteLn('Champion of the Ridge: ', Champ, '  (bested the Ashen Wyrm)');
    WriteLn;
  end;

  TextColor(LightCyan);
  WriteLn('Rank  ', PadRight('Warrior', 31), 'Lvl         XP   Weapon');
  TextColor(DarkGray);
  WriteLn('----------------------------------------------------------------------------');

  for i := 1 to Count do
  begin
    if (HighlightName <> '') and
       (UpperCase(Trim(Top[i].Name)) = UpperCase(Trim(HighlightName))) then
      TextColor(LightGreen)
    else if i = 1 then
      TextColor(Yellow)
    else
      TextColor(LightGray);

    if (Top[i].WeaponIndex >= 1) and (Top[i].WeaponIndex <= High(WEAPONS)) then
      WeaponName := WEAPONS[Top[i].WeaponIndex].Name
    else
      WeaponName := '?';

    Shown := Top[i].Name;
    if (Champ <> '') and (UpperCase(Trim(Top[i].Name)) = UpperCase(Champ)) then
      Shown := Shown + ' *';

    WriteLn('#', i:2, '   ',
            PadRight(Shown, 30), ' ',
            Top[i].Level:3, '  ',
            Top[i].XP:9, '   ',
            WeaponName);
  end;

  TextColor(LightGray);
end;

procedure ShowLeaderboard(const CurrentPlayerName: string);
begin
  ClrScr;
  TextColor(Yellow);
  WriteLn('===================================================================');
  WriteLn('                  HALL OF FAME - HEROES OF SOUTH RIDGE             ');
  WriteLn('===================================================================');
  PrintTopRankings(15, CurrentPlayerName);
  Pause;
end;

{ Gets the warrior out of bed: a night at the Inn restores them fully,
  and anything that happened while they slept is reported. }
procedure WakeUp(var P: TPlayer);
var
  Rested: Boolean;
begin
  Rested := P.AsleepAtInn and (Trunc(Date) > P.InnPaidDay);
  if Rested then
  begin
    P.HP := P.MaxHP;
    P.MP := P.MaxMP;
  end;

  if Rested or (P.NightNews <> '') or (not P.AsleepAtInn) then
  begin
    ClrScr;
    TextColor(Yellow);
    WriteLn('--- You Wake ---');
    WriteLn;
    if Rested then
    begin
      TextColor(LightGreen);
      WriteLn('You wake in a warm bed at the South Ridge Inn after a full night''s sleep.');
      WriteLn('HP and MP fully restored (', P.HP, '/', P.MaxHP, ' HP, ', P.MP, '/', P.MaxMP, ' MP).');
    end
    else if P.AsleepAtInn then
    begin
      TextColor(LightGray);
      WriteLn('You get up from your room at the Inn. A nap is not a night''s sleep.');
    end
    else
    begin
      TextColor(LightGray);
      WriteLn('You wake on the cold cobbles where you dropped, stiff and damp with dew.');
    end;

    if P.NightNews <> '' then
    begin
      WriteLn;
      TextColor(LightRed);
      WriteLn('While you slept: ', P.NightNews);
    end;
    TextColor(LightGray);
    Pause;
  end;

  P.AsleepAtInn := False;
  P.NightNews := '';
  SavePlayer(P);
end;

function LoginPlayer(var P: TPlayer): Boolean;
var
  InputName: string;
  InputPin: string;
  ExistingRec: TPlayer;
  FoundIdx: LongInt;
  Attempts: Integer;
  Choice: Char;
begin
  LoginPlayer := False;
  CurrentPlayerIndex := -1;
  SessionSaveCount := 0;

  repeat
    ClrScr;
    TextColor(LightRed);
    WriteLn('===================================================================');
    WriteLn('                         THE SOUTH RIDGE                           ');
    WriteLn('                       -------------------                         ');
    WriteLn('               This realm is still in development.                 ');
    WriteLn('        It will occasionally be wiped after an update.             ');
    WriteLn('===================================================================');
    TextColor(Yellow);
    WriteLn('--- TOP WARRIORS OF THE REALM ---');
    PrintTopRankings(5, '');
    WriteLn;
    TextColor(LightGray);
    Write('Enter your warrior''s name (or blank to quit): ');
    TextColor(White);
    InputName := Trim(ReadInput(30, False));
    TextColor(LightGray);

    if InputName = '' then
      Exit;

    FoundIdx := FindPlayerByName(InputName, ExistingRec);

    if FoundIdx >= 0 then
    begin
      Attempts := 0;
      repeat
        Inc(Attempts);
        Write('Enter PIN for ', ExistingRec.Name, ': ');
        TextColor(White);
        InputPin := Trim(ReadInput(16, True));
        TextColor(LightGray);

        if HashPin(ExistingRec.Name, InputPin) = ExistingRec.Pin then
        begin
          P := ExistingRec;
          CurrentPlayerIndex := FoundIdx;
          SessionSaveCount := ExistingRec.SaveCount;
          TextColor(LightGreen);
          WriteLn;
          WriteLn('Welcome back, ', P.Name, ' (Level ', P.Level, ')!');
          TextColor(LightGray);
          Pause;
          CheckDailyReset(P);
          WakeUp(P);
          if P.Calling = CL_NONE then
          begin
            ChooseCalling(P, False);
            SavePlayer(P);
          end;
          LoginPlayer := True;
          Exit;
        end
        else
        begin
          TextColor(Red);
          WriteLn('Incorrect PIN (', Attempts, '/3).');
          TextColor(LightGray);
          Delay(2000); { Slows down PIN guessing }
        end;
      until Attempts >= 3;

      WriteLn('Too many failed PIN attempts. Disconnecting.');
      Delay(1000);
      Exit;
    end
    else
    begin
      WriteLn;
      TextColor(Yellow);
      Write('No warrior named "', InputName, '" exists. Create new character? [Y/N]: ');
      TextColor(LightGray);
      Choice := UpCase(GetKey);
      WriteLn(Choice);

      if Choice = 'Y' then
      begin
        if CreateNewCharacter(P, InputName) then
        begin
          TextColor(LightGreen);
          WriteLn;
          WriteLn('Character created! Entering South Ridge...');
          TextColor(LightGray);
          Pause;
          LoginPlayer := True;
          Exit;
        end;
      end;
    end;
  until False;
end;

procedure ShowStats(const P: TPlayer);
begin
  ClrScr;
  TextColor(LightCyan);
  WriteLn('=== ', P.Name, ' (Level ', P.Level, ' ', CallingName(P.Calling), ') ===');
  TextColor(LightGray);
  WriteLn('Experience : ', P.XP, ' / ', XPForNextLevel(P.Level), ' XP');
  WriteLn('Hit Points : ', P.HP, ' / ', P.MaxHP);
  WriteLn('Magic Pts  : ', P.MP, ' / ', P.MaxMP);
  WriteLn('Strength   : ', P.Strength);
  WriteLn('Gold (Hand): ', P.Gold);
  WriteLn('Gold (Bank): ', P.BankGold);
  WriteLn('Fights Left: ', P.FightsLeft);
  if IsWanted(P) then
  begin
    TextColor(LightRed);
    WriteLn('Infamy     : ', P.Infamy, ' - WANTED, bounty ', BountyFor(P), ' gold');
    TextColor(LightGray);
  end
  else
    WriteLn('Infamy     : ', P.Infamy, ' / ', WANTED_AT, ' (a bounty is posted at ', WANTED_AT, ')');
  WriteLn('Weapon     : ', WEAPONS[P.WeaponIndex].Name, ' (+', WEAPONS[P.WeaponIndex].StatBonus, ' Atk)');
  WriteLn('Armor      : ', ARMORS[P.ArmorIndex].Name, ' (+', ARMORS[P.ArmorIndex].StatBonus, ' Def)');
  Pause;
end;

{ A random forest creature for a warrior of this level: any monster whose
  level range covers it. If none does (a gap, or a level past every cap),
  the toughest group the warrior has already outgrown the start of is used. }
function PickMonster(Level: Integer): TMonster;
var
  i, Count, Pick, BestMin: Integer;
begin
  Count := 0;
  for i := 1 to High(MONSTERS) do
    if (Level >= MONSTERS[i].MinLevel) and (Level <= MONSTERS[i].MaxLevel) then
      Inc(Count);

  if Count = 0 then
  begin
    { Fall back to the monsters with the highest MinLevel at or below Level }
    BestMin := -1;
    for i := 1 to High(MONSTERS) do
      if (MONSTERS[i].MinLevel <= Level) and (MONSTERS[i].MinLevel > BestMin) then
        BestMin := MONSTERS[i].MinLevel;
    if BestMin < 0 then
    begin
      PickMonster := MONSTERS[1];
      Exit;
    end;
    for i := 1 to High(MONSTERS) do
      if MONSTERS[i].MinLevel = BestMin then
        Inc(Count);
  end
  else
    BestMin := -1;

  Pick := Random(Count);
  for i := 1 to High(MONSTERS) do
    if ((BestMin < 0) and (Level >= MONSTERS[i].MinLevel) and (Level <= MONSTERS[i].MaxLevel)) or
       ((BestMin >= 0) and (MONSTERS[i].MinLevel = BestMin)) then
    begin
      if Pick = 0 then
      begin
        PickMonster := MONSTERS[i];
        Exit;
      end;
      Dec(Pick);
    end;
  PickMonster := MONSTERS[1]; { Not reached }
end;

function IsChampion(const P: TPlayer): Boolean;
var
  Champ: string;
begin
  Champ := GetChampion;
  IsChampion := (Champ <> '') and (UpperCase(Champ) = UpperCase(Trim(P.Name)));
end;

{ Menu key for the Nth skill listed: 1-9, then A-Z }
function SkillKey(N: Integer): Char;
begin
  if N <= 9 then
    SkillKey := Chr(Ord('0') + N)
  else
    SkillKey := Chr(Ord('A') + N - 10);
end;

{ The reverse of SkillKey; 0 if the key is not a skill key }
function SkillFromKey(C: Char): Integer;
begin
  C := UpCase(C);
  if (C >= '1') and (C <= '9') then
    SkillFromKey := Ord(C) - Ord('0')
  else if (C >= 'A') and (C <= 'Z') then
    SkillFromKey := Ord(C) - Ord('A') + 10
  else
    SkillFromKey := 0;
end;

function CastCombatSkill(var P: TPlayer; const EnemyName: string; var EnemyHP: LongInt): Boolean;
var
  i, Pick, Shown, NextLocked: Integer;
  Slot: array[1..MAX_SKILL_KEYS] of Integer;
  EffectAmt: LongInt;
  Choice: Char;
begin
  CastCombatSkill := False;
  WriteLn;
  TextColor(LightCyan);
  WriteLn('--- Combat Skills (MP: ', P.MP, '/', P.MaxMP, ') ---');
  TextColor(LightGray);

  { Only skills this warrior can use right now are listed, keyed 1-9 then
    A-Z, so the list stays short. The next one to unlock gets one line. }
  Shown := 0;
  NextLocked := 0;
  for i := 1 to High(SKILLS) do
    if SkillUsable(P, i) then
    begin
      if P.Level >= SKILLS[i].MinLevel then
      begin
        if Shown < MAX_SKILL_KEYS then
        begin
          Inc(Shown);
          Slot[Shown] := i;
          if SKILLS[i].Calling <> CL_NONE then
            TextColor(Yellow);
          WriteLn('[', SkillKey(Shown), '] ', SKILLS[i].Name, ' (', SKILLS[i].MPCost,
                  ' MP) - Base Power: ', SKILLS[i].Power);
          TextColor(LightGray);
        end;
      end
      else if (NextLocked = 0) or (SKILLS[i].MinLevel < SKILLS[NextLocked].MinLevel) then
        NextLocked := i;
    end;
  if NextLocked > 0 then
  begin
    TextColor(DarkGray);
    WriteLn('    (Your next skill unlocks at level ', SKILLS[NextLocked].MinLevel, ')');
    TextColor(LightGray);
  end;
  WriteLn('[0] Cancel');
  Write('Choose skill: ');

  Choice := UpCase(GetKey);
  WriteLn(Choice);

  Pick := SkillFromKey(Choice);
  if (Pick >= 1) and (Pick <= Shown) then
  begin
    Pick := Slot[Pick];

    if P.MP < SKILLS[Pick].MPCost then
    begin
      TextColor(Red);
      WriteLn('Not enough MP!');
      TextColor(LightGray);
      Exit;
    end;

    P.MP := P.MP - SKILLS[Pick].MPCost;
    EffectAmt := SkillEffect(P, Pick);

    if SKILLS[Pick].IsHeal then
    begin
      if EffectAmt > P.MaxHP - P.HP then
        P.HP := P.MaxHP
      else
        P.HP := P.HP + EffectAmt;
      TextColor(LightGreen);
      WriteLn('You channel ', SKILLS[Pick].Name, ' and restore ', EffectAmt, ' HP!');
    end
    else
    begin
      EnemyHP := EnemyHP - EffectAmt;
      TextColor(LightMagenta);
      WriteLn('You unleash ', SKILLS[Pick].Name, ' on ', EnemyName, ' for ', EffectAmt, ' magic damage!');
    end;

    TextColor(LightGray);
    CastCombatSkill := True;
  end;
end;

function CallingName(C: Byte): string;
begin
  if (C >= 1) and (C <= NR_CALLINGS) then
    CallingName := CALLINGS[C].Name
  else
    CallingName := 'Wanderer';
end;

{ Asks the warrior to pick a calling. A new character also gets that
  calling's starting stats; an existing one keeps the stats they have. }
procedure ChooseCalling(var P: TPlayer; NewChar: Boolean);
var
  i: Integer;
  C: Char;
  Pick: Byte;
begin
  ClrScr;
  TextColor(Yellow);
  WriteLn('--- Choose Your Calling ---');
  TextColor(LightGray);
  WriteLn('Every warrior who comes to South Ridge comes for a reason.');
  WriteLn('Your calling shapes how you grow, and it cannot be changed.');
  WriteLn;
  for i := 1 to NR_CALLINGS do
  begin
    TextColor(Yellow);
    Write('[', CALLINGS[i].Key, '] ');
    TextColor(LightCyan);
    Write(PadRight(CALLINGS[i].Name, 8));
    TextColor(DarkGray);
    if NewChar then
      WriteLn('Starts ', CALLINGS[i].StartHP, ' HP, ', CALLINGS[i].StartMP, ' MP, ',
              CALLINGS[i].StartStr, ' Str. Each level: +', CALLINGS[i].GainHP, ' HP, +',
              CALLINGS[i].GainMP, ' MP, +', CALLINGS[i].GainStr, ' Str')
    else
      WriteLn('Each level: +', CALLINGS[i].GainHP, ' HP, +', CALLINGS[i].GainMP,
              ' MP, +', CALLINGS[i].GainStr, ' Str');
    TextColor(LightGray);
    WriteLn('    ', CALLINGS[i].Line1);
    WriteLn('    ', CALLINGS[i].Line2);
    WriteLn;
  end;

  Pick := CL_NONE;
  repeat
    Write('Your calling: ');
    C := UpCase(GetKey);
    WriteLn(C);
    for i := 1 to NR_CALLINGS do
      if C = CALLINGS[i].Key then
        Pick := i;
  until Pick <> CL_NONE;

  P.Calling := Pick;
  if NewChar then
  begin
    P.MaxHP := CALLINGS[Pick].StartHP;
    P.HP := P.MaxHP;
    P.MaxMP := CALLINGS[Pick].StartMP;
    P.MP := P.MaxMP;
    P.Strength := CALLINGS[Pick].StartStr;
  end;
  TextColor(LightGreen);
  WriteLn('You walk on as a ', CALLINGS[Pick].Name, '.');
  TextColor(LightGray);
end;

procedure LevelUpGains(const P: TPlayer; var HP, MP, Str: Integer);
begin
  if (P.Calling >= 1) and (P.Calling <= NR_CALLINGS) then
  begin
    HP := CALLINGS[P.Calling].GainHP;
    MP := CALLINGS[P.Calling].GainMP;
    Str := CALLINGS[P.Calling].GainStr;
  end
  else
  begin
    HP := 12;
    MP := 6;
    Str := 3;
  end;
end;

function DailyAmbushes(const P: TPlayer): Integer;
begin
  if P.Calling = CL_ROGUE then
    DailyAmbushes := AMBUSHES_PER_DAY + 1
  else
    DailyAmbushes := AMBUSHES_PER_DAY;
end;

function SkillUsable(const P: TPlayer; i: Integer): Boolean;
begin
  SkillUsable := (SKILLS[i].Calling = CL_NONE) or (SKILLS[i].Calling = P.Calling);
end;

{ Damage (or healing) from one cast of skill i }
function SkillEffect(const P: TPlayer; i: Integer): LongInt;
var
  E: LongInt;
begin
  E := SKILLS[i].Power + Random(P.Level * 4 + 1);
  if (P.Calling = CL_MAGE) and (not SKILLS[i].IsHeal) then
    E := (E * MAGE_SPELL_PCT) div 100;
  SkillEffect := E;
end;

{ One weapon blow, before the target's armor. Crit is set on a Rogue's
  critical hit. }
function WeaponDamage(const P: TPlayer; var Crit: Boolean): LongInt;
var
  D: LongInt;
begin
  D := (P.Strength div 2) + Random(P.Strength) + WEAPONS[P.WeaponIndex].StatBonus;
  Crit := (P.Calling = CL_ROGUE) and (Random(100) < ROGUE_CRIT_PCT);
  if Crit then
    D := D * 2;
  WeaponDamage := D;
end;

{ How much damage the warrior's armor soaks from each ordinary blow }
function ArmorValue(const P: TPlayer): LongInt;
begin
  if P.Calling = CL_FIGHTER then
    ArmorValue := (LongInt(ARMORS[P.ArmorIndex].StatBonus) * FIGHTER_ARMOR_PCT) div 100
  else
    ArmorValue := ARMORS[P.ArmorIndex].StatBonus;
end;

function IsWanted(const R: TPlayer): Boolean;
begin
  IsWanted := R.Infamy >= WANTED_AT;
end;

{ Part of the outlaw's vault the Sheriff seizes when they are brought in }
function SeizedFor(const R: TPlayer): LongInt;
begin
  if R.BankGold <= 0 then
    SeizedFor := 0
  else
    SeizedFor := (R.BankGold div 100) * BOUNTY_SEIZE_PCT;
end;

{ What a bounty hunter is paid for bringing this outlaw in (not counting
  the gold in their pocket) }
function BountyFor(const R: TPlayer): LongInt;
begin
  BountyFor := BOUNTY_PER_LEVEL * LongInt(R.Level) + BOUNTY_PER_DEED * LongInt(R.Infamy) +
               SeizedFor(R);
end;

{ Records an evil deed. The caller saves the warrior. }
procedure AddInfamy(var P: TPlayer; Points: Integer);
var
  WasWanted: Boolean;
begin
  WasWanted := IsWanted(P);
  P.Infamy := P.Infamy + Points;
  if P.Infamy > MAX_INFAMY then
    P.Infamy := MAX_INFAMY;
  TextColor(DarkGray);
  if IsWanted(P) then
    WriteLn('(An evil deed. Infamy +', Points, ': ', P.Infamy, ' - you are WANTED.)')
  else
    WriteLn('(An evil deed. Infamy +', Points, ': ', P.Infamy, ' of ', WANTED_AT,
            ' before a bounty is posted.)');
  if IsWanted(P) and (not WasWanted) then
  begin
    TextColor(LightRed);
    WriteLn;
    WriteLn('*** The Sheriff nails a fresh poster to the Town Hall door. It has your face on it. ***');
    WriteLn('A bounty of ', BountyFor(P), ' gold is on your head. While you sleep, no lock');
    WriteLn('and no innkeeper will keep the bounty hunters out.');
    PostNews('WANTED: The Sheriff has posted a bounty of ' + IntToStr(BountyFor(P)) +
             ' gold on ' + P.Name + '.');
  end;
  TextColor(LightGray);
end;

end.
