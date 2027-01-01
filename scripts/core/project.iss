; Puts pwsh72exe.Cli on the PATH when asked, and takes it off again when uninstalled.
[Setup]
ChangesEnvironment=yes

[Tasks]
Name: addtopath; Description: "Add pwsh72exe.Cli to PATH"; GroupDescription: "Command line:"; Flags: unchecked

[Registry]
Root: HKCU; Subkey: "Environment"; ValueType: expandsz; ValueName: "Path"; ValueData: "{olddata};{app}"; Tasks: addtopath; Check: NeedsAddPath(ExpandConstant('{app}'))

[Code]
function NeedsAddPath(param: string): Boolean;
var
  path: string;
begin
  if not RegQueryStringValue(HKCU, 'Environment', 'Path', path) then
  begin
    Result := True;
    Exit;
  end;
  Result := Pos(';' + Lowercase(param) + ';', ';' + Lowercase(path) + ';') = 0;
end;

procedure CurUninstallStepChanged(step: TUninstallStep);
var
  path: string;
begin
  if step <> usPostUninstall then Exit;
  if not RegQueryStringValue(HKCU, 'Environment', 'Path', path) then Exit;
  path := ';' + path + ';';
  // Not on it, so leave it alone.
  if Pos(';' + Lowercase(ExpandConstant('{app}')) + ';', Lowercase(path)) = 0 then Exit;
  StringChangeEx(path, ';' + ExpandConstant('{app}') + ';', ';', True);
  if (Length(path) > 0) and (path[1] = ';') then Delete(path, 1, 1);
  if (Length(path) > 0) and (path[Length(path)] = ';') then Delete(path, Length(path), 1);
  RegWriteExpandStringValue(HKCU, 'Environment', 'Path', path);
end;
