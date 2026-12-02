{$MODE TP}
unit AnsiArt;

{ Draws classic ANSI art (.ANS files, as saved by PabloDraw or Moebius)
  as a full screen.

  Art files are 80 columns wide, saved in the old DOS character set
  (CP437). On Linux (the VPS, over SSH) the art is sent straight to the
  player's terminal, which draws the colors itself, with every CP437
  character translated to UTF-8 so the blocks and box lines show up right.
  Crt is then put back in step with the screen. On Windows (local builds)
  the art is drawn through Crt, whose console shows CP437 natively.

  Live values: the artist can type @-codes anywhere in the art, such as
  @NAME@ or @GOLD@. Before drawing, the game calls SetArtVar('GOLD', ...)
  and the code is replaced by the value, in the colors the artist used.
  The code's full width, both @ signs included, is the space the value
  gets: it is padded with spaces or cut to fit, so nothing else moves.
  Pad a code with underscores to give a value more room: @GOLD________@
  is 14 columns wide. Unknown codes are drawn as typed.

  @CURSOR@ marks where the cursor should wait after the art is drawn,
  usually right after a "Your choice:" prompt drawn into the art.

  Everything after the end-of-file marker (Ctrl-Z) is ignored, which
  skips the SAUCE information block most art editors add. }

interface

uses
  Crt, SysUtils;

const
  MAX_ART_VARS  = 40;
  MAX_ART_BYTES = 65000;

var
  { Where @CURSOR@ was in the last art drawn, or 0 if it had none }
  ArtCursorX, ArtCursorY: Integer;

procedure ClearArtVars;
procedure SetArtVar(const Name, Value: string);
function ShowArt(const FileName: string): Boolean;

implementation

{$IFDEF UNIX}
uses
  BaseUnix;
{$ENDIF}

const
  SCREEN_W = 80;
  SCREEN_H = 25;

  { ANSI color numbers (red = 1) to Crt color numbers (blue = 1) }
  ANSI_TO_CRT: array[0..7] of Byte = (0, 4, 2, 6, 1, 5, 3, 7);

  { Unicode for CP437 characters 128-255, generated from Python's cp437 codec }
  CP437_HIGH: array[128..255] of Word = (
    $00C7, $00FC, $00E9, $00E2, $00E4, $00E0, $00E5, $00E7,
    $00EA, $00EB, $00E8, $00EF, $00EE, $00EC, $00C4, $00C5,
    $00C9, $00E6, $00C6, $00F4, $00F6, $00F2, $00FB, $00F9,
    $00FF, $00D6, $00DC, $00A2, $00A3, $00A5, $20A7, $0192,
    $00E1, $00ED, $00F3, $00FA, $00F1, $00D1, $00AA, $00BA,
    $00BF, $2310, $00AC, $00BD, $00BC, $00A1, $00AB, $00BB,
    $2591, $2592, $2593, $2502, $2524, $2561, $2562, $2556,
    $2555, $2563, $2551, $2557, $255D, $255C, $255B, $2510,
    $2514, $2534, $252C, $251C, $2500, $253C, $255E, $255F,
    $255A, $2554, $2569, $2566, $2560, $2550, $256C, $2567,
    $2568, $2564, $2565, $2559, $2558, $2552, $2553, $256B,
    $256A, $2518, $250C, $2588, $2584, $258C, $2590, $2580,
    $03B1, $00DF, $0393, $03C0, $03A3, $03C3, $00B5, $03C4,
    $03A6, $0398, $03A9, $03B4, $221E, $03C6, $03B5, $2229,
    $2261, $00B1, $2265, $2264, $2320, $2321, $00F7, $2248,
    $00B0, $2219, $00B7, $221A, $207F, $00B2, $25A0, $00A0
  );

type
  TArtBuf = array[1..MAX_ART_BYTES] of Char;

var
  VarNames: array[1..MAX_ART_VARS] of string[20];
  VarValues: array[1..MAX_ART_VARS] of string;
  VarCount: Integer;

  Buf: TArtBuf;
  BufLen: LongInt;

  { Where the art has put the cursor, and its current colors }
  CurX, CurY, SavedX, SavedY: Integer;
  WrapPending: Boolean;
  Fg, Bg: Byte;
  Bold, Blink: Boolean;

{$IFDEF UNIX}
  RawBuf: string[255];
{$ENDIF}

procedure ClearArtVars;
begin
  VarCount := 0;
end;

procedure SetArtVar(const Name, Value: string);
var
  i: Integer;
  Key: string;
begin
  Key := UpperCase(Name);
  for i := 1 to VarCount do
    if VarNames[i] = Key then
    begin
      VarValues[i] := Value;
      Exit;
    end;
  if VarCount < MAX_ART_VARS then
  begin
    Inc(VarCount);
    VarNames[VarCount] := Key;
    VarValues[VarCount] := Value;
  end;
end;

function FindVar(const Name: string): Integer;
var
  i: Integer;
begin
  FindVar := 0;
  for i := 1 to VarCount do
    if VarNames[i] = Name then
    begin
      FindVar := i;
      Exit;
    end;
end;

{ ---- Output: raw to the terminal on Linux, through Crt on Windows ---- }

{$IFDEF UNIX}
procedure RawFlush;
begin
  if Length(RawBuf) > 0 then
    fpWrite(1, RawBuf[1], Length(RawBuf));
  RawBuf := '';
end;

procedure RawPut(const S: string);
begin
  if Length(RawBuf) + Length(S) > 250 then
    RawFlush;
  RawBuf := RawBuf + S;
end;

function Utf8(Code: Word): string;
begin
  if Code < $80 then
    Utf8 := Chr(Code)
  else if Code < $800 then
    Utf8 := Chr($C0 or (Code shr 6)) + Chr($80 or (Code and $3F))
  else
    Utf8 := Chr($E0 or (Code shr 12)) + Chr($80 or ((Code shr 6) and $3F)) +
            Chr($80 or (Code and $3F));
end;
{$ENDIF}

procedure ApplyColors;
begin
{$IFNDEF UNIX}
  { On the Windows console the top attribute bit is a bright background,
    which is how "iCE color" art uses blink }
  TextAttr := ANSI_TO_CRT[Fg] + 8 * Ord(Bold) + 16 * ANSI_TO_CRT[Bg] + 128 * Ord(Blink);
{$ENDIF}
end;

procedure MoveTo(X, Y: Integer);
begin
  if X < 1 then X := 1;
  if X > SCREEN_W then X := SCREEN_W;
  if Y < 1 then Y := 1;
  if Y > SCREEN_H then Y := SCREEN_H;
  CurX := X;
  CurY := Y;
  WrapPending := False;
{$IFNDEF UNIX}
  GotoXY(CurX, CurY);
{$ENDIF}
end;

{ One visible character at the cursor, which then moves right.

  Wrapping works the way modern terminals do it, on both platforms: after
  a character lands in the last column the cursor waits there, and only
  wraps when the next character arrives. So a full 80-column line followed
  by a line break moves down one line, not two. }
procedure PutChar(C: Char);
begin
  if WrapPending then
  begin
    WrapPending := False;
    if CurY < SCREEN_H then
      MoveTo(1, CurY + 1);
  end;
{$IFDEF UNIX}
  if Ord(C) >= 128 then
    RawPut(Utf8(CP437_HIGH[Ord(C)]))
  else
    RawPut(C);
{$ELSE}
  { Writing the bottom-right cell would scroll the whole screen }
  if not ((CurX = SCREEN_W) and (CurY = SCREEN_H)) then
    Write(C);
{$ENDIF}
  if CurX < SCREEN_W then
    Inc(CurX)
  else
    WrapPending := True;
end;

{ ---- ANSI escape codes ---- }

function ParamAt(const Params: string; Index, Default: Integer): Integer;
var
  i, n, Code, Value: Integer;
  Part: string;
begin
  ParamAt := Default;
  n := 1;
  Part := '';
  for i := 1 to Length(Params) + 1 do
  begin
    if (i > Length(Params)) or (Params[i] = ';') then
    begin
      if n = Index then
      begin
        if Part <> '' then
        begin
          Val(Part, Value, Code);
          if Code = 0 then
            ParamAt := Value;
        end;
        Exit;
      end;
      Inc(n);
      Part := '';
    end
    else
      Part := Part + Params[i];
  end;
end;

procedure DoColors(const Params: string);
var
  i, n, Code, Value: Integer;
  Part: string;
begin
  Part := '';
  for i := 1 to Length(Params) + 1 do
  begin
    if (i > Length(Params)) or (Params[i] = ';') then
    begin
      Value := 0;
      if Part <> '' then
      begin
        Val(Part, n, Code);
        if Code = 0 then
          Value := n;
      end;
      case Value of
        0:        begin Fg := 7; Bg := 0; Bold := False; Blink := False; end;
        1:        Bold := True;
        2, 22:    Bold := False;
        5:        Blink := True;
        25:       Blink := False;
        30..37:   Fg := Value - 30;
        39:       Fg := 7;
        40..47:   Bg := Value - 40;
        49:       Bg := 0;
        90..97:   begin Fg := Value - 90; Bold := True; end;
        100..107: begin Bg := Value - 100; Blink := True; end;
      end;
      Part := '';
    end
    else
      Part := Part + Params[i];
  end;
  ApplyColors;
end;

procedure DoEscape(const Params: string; Final: Char);
begin
{$IFDEF UNIX}
  { The terminal understands these itself; we only keep count of where
    the cursor goes }
  RawPut(#27'[' + Params + Final);
{$ENDIF}
  case Final of
    'H', 'f': MoveTo(ParamAt(Params, 2, 1), ParamAt(Params, 1, 1));
    'A': MoveTo(CurX, CurY - ParamAt(Params, 1, 1));
    'B': MoveTo(CurX, CurY + ParamAt(Params, 1, 1));
    'C': MoveTo(CurX + ParamAt(Params, 1, 1), CurY);
    'D': MoveTo(CurX - ParamAt(Params, 1, 1), CurY);
    'J': if ParamAt(Params, 1, 0) = 2 then
         begin
{$IFDEF UNIX}
           RawPut(#27'[H'); { DOS art expects a clear screen to home the cursor }
           CurX := 1;
           CurY := 1;
{$ELSE}
           ClrScr;
           MoveTo(1, 1);
{$ENDIF}
         end;
    'K': begin
{$IFNDEF UNIX}
           ClrEol;
{$ENDIF}
         end;
    'm': DoColors(Params);
    's': begin
           SavedX := CurX;
           SavedY := CurY;
         end;
    'u': MoveTo(SavedX, SavedY);
  end;
end;

{ ---- @-codes ---- }

function IsCodeChar(C: Char): Boolean;
begin
  IsCodeChar := C in ['A'..'Z', 'a'..'z', '0'..'9', '_'];
end;

{ Tries to read an @-code starting at Buf[i]. If it is one, draws it and
  returns the index just past it; otherwise returns 0. }
function TryCode(i: LongInt): LongInt;
var
  j: LongInt;
  Name, Value: string;
  Width, k, Slot: Integer;
begin
  TryCode := 0;
  j := i + 1;
  while (j <= BufLen) and (j - i <= 40) and IsCodeChar(Buf[j]) do
    Inc(j);
  if (j > BufLen) or (Buf[j] <> '@') or (j = i + 1) then
    Exit;

  Name := '';
  for k := i + 1 to j - 1 do
    Name := Name + Buf[k];
  Width := Length(Name) + 2;
  while (Length(Name) > 0) and (Name[Length(Name)] = '_') do
    Delete(Name, Length(Name), 1);
  Name := UpperCase(Name);

  if Name = 'CURSOR' then
  begin
    ArtCursorX := CurX;
    ArtCursorY := CurY;
    Value := '';
  end
  else
  begin
    Slot := FindVar(Name);
    if Slot = 0 then
      Exit; { Unknown code: drawn as typed }
    Value := VarValues[Slot];
  end;

  if Length(Value) > Width then
    Value := Copy(Value, 1, Width);
  while Length(Value) < Width do
    Value := Value + ' ';
  for k := 1 to Length(Value) do
    PutChar(Value[k]);
  TryCode := j + 1;
end;

{ ---- Drawing ---- }

{ Finds an art file: as given (relative to the folder the game runs in,
  which holds PLAYER.DAT), or else next to the game program itself, so
  the art folder can sit beside the executable }
function FindArt(const FileName: string): string;
var
  Beside: string;
begin
  FindArt := '';
  if FileExists(FileName) then
    FindArt := FileName
  else
  begin
    Beside := ExtractFilePath(ParamStr(0)) + FileName;
    if FileExists(Beside) then
      FindArt := Beside;
  end;
end;

function LoadArt(const Wanted: string): Boolean;
var
  F: file;
  Got: LongInt;
  OldMode: Byte;
  FileName: string;
begin
  LoadArt := False;
  BufLen := 0;
  FileName := FindArt(Wanted);
  if FileName = '' then
    Exit;
  OldMode := FileMode;
  FileMode := 0; { Read only, so a busy file still opens }
  Assign(F, FileName);
  {$I-} Reset(F, 1); {$I+}
  FileMode := OldMode;
  if IOResult <> 0 then
    Exit;
  Got := FileSize(F);
  if Got > MAX_ART_BYTES then
    Got := MAX_ART_BYTES;
  {$I-} BlockRead(F, Buf, Got, BufLen); {$I+}
  Close(F);
  LoadArt := (IOResult = 0) and (BufLen > 0);
end;

{ Draws the art full screen. Returns False (and draws nothing) if the file
  is missing, so callers can fall back to a plain text screen. }
function ShowArt(const FileName: string): Boolean;
var
  i, Next: LongInt;
  C: Char;
  Params: string;
begin
  ShowArt := False;
  ArtCursorX := 0;
  ArtCursorY := 0;
  if not LoadArt(FileName) then
    Exit;

  Fg := 7;
  Bg := 0;
  Bold := False;
  Blink := False;
  SavedX := 1;
  SavedY := 1;
  TextAttr := LightGray;
  ClrScr;
{$IFDEF UNIX}
  { Make Crt send plain grey to the terminal and believe the cursor is
    home, so that the end of ShowArt can put both back exactly as Crt
    thinks they are }
  Write(' ');
  GotoXY(1, 1);
  Flush(Output);
  RawBuf := '';
{$ENDIF}
  MoveTo(1, 1);

  i := 1;
  while i <= BufLen do
  begin
    C := Buf[i];
    if C = #26 then
      Break; { End of art; a SAUCE block may follow }

    if (C = #27) and (i < BufLen) and (Buf[i + 1] = '[') then
    begin
      Params := '';
      i := i + 2;
      while (i <= BufLen) and (Buf[i] in ['0'..'9', ';', '?', '=']) and (Length(Params) < 40) do
      begin
        Params := Params + Buf[i];
        Inc(i);
      end;
      if i <= BufLen then
        DoEscape(Params, Buf[i]);
      Inc(i);
    end
    else if C = #13 then
    begin
{$IFDEF UNIX}
      RawPut(#13);
{$ENDIF}
      MoveTo(1, CurY);
      Inc(i);
    end
    else if C = #10 then
    begin
{$IFDEF UNIX}
      RawPut(#13#10);
{$ENDIF}
      MoveTo(1, CurY + 1);
      Inc(i);
    end
    else if C = #9 then
    begin
      repeat
        PutChar(' ');
      until (CurX mod 8 = 1) or (CurX >= SCREEN_W);
      Inc(i);
    end
    else if C = '@' then
    begin
      Next := TryCode(i);
      if Next > 0 then
        i := Next
      else
      begin
        PutChar(C);
        Inc(i);
      end;
    end
    else if Ord(C) < 32 then
    begin
      PutChar(' '); { Rare CP437 picture characters (faces, arrows) }
      Inc(i);
    end
    else
    begin
      PutChar(C);
      Inc(i);
    end;
  end;

{$IFDEF UNIX}
  { Back to plain grey with the cursor home: exactly what Crt believes }
  RawPut(#27'[0m'#27'[1;1H');
  RawFlush;
{$ENDIF}
  TextAttr := LightGray;
  if ArtCursorX > 0 then
    GotoXY(ArtCursorX, ArtCursorY)
  else if CurX = 1 then
    GotoXY(1, CurY)
  else if CurY < SCREEN_H then
    GotoXY(1, CurY + 1)
  else
    GotoXY(1, SCREEN_H);
  ShowArt := True;
end;

end.
