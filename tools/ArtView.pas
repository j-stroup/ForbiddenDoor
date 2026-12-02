{$MODE TP}
{$UNITPATH ..}
program ArtView;

{ Shows an ANSI art file the way the game will, so art can be checked
  before it goes in. Sample values fill in the common @-codes.

  Build (from the repo folder):   fpc tools/ArtView.pas
  Run:                            tools/ArtView art/test.ans          (Linux)
                                  tools\ArtView art\test.ans          (Windows) }

uses
  Crt, AnsiArt;

var
  Key: Char;

begin
  if ParamCount < 1 then
  begin
    WriteLn('Usage: ArtView <file.ans>');
    Halt(1);
  end;

  ClearArtVars;
  SetArtVar('NAME', 'Sample Warrior');
  SetArtVar('GOLD', '12345');
  SetArtVar('HP', '180/240');
  SetArtVar('MP', '60/96');
  SetArtVar('LEVEL', '13');

  if not ShowArt(ParamStr(1)) then
  begin
    WriteLn('Could not open ', ParamStr(1));
    Halt(1);
  end;

  if ArtCursorX = 0 then
    Write('(press a key)');
  Key := ReadKey;
  if Key = #0 then
    ReadKey;
  ClrScr;
end.
