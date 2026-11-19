function verify_obstruction_results()
% Quantitative acceptance for the obstruction-scenario cases.
% Same metric set as verify_school_results, plus beacon-chain evidence:
% the map availability must be traceable to geometry (blockedNow / firstRx),
% not asserted. Expected pattern (documented, not hard-coded as pass/fail):
%   o1_relay_blocked: firstRx ~= 8.9 s (shadow until egoX ~= 42.3)
%                     blind cruise into the zone -> entry overspeed
%   o3_direct:        firstRx ~= 0.05 s, building present, no overspeed
%   o2_relay_clear:   firstRx ~= 0.05 s, building removed,  no overspeed
out='results_obstruction_scenario';
allCases={'obstr_o1_relay_blocked.csv','obstr_o2_relay_clear.csv','obstr_o3_direct.csv'};
vInLim=30/3.6; vOutLim=60/3.6;
% Per-copy verification: each copy produces only its own subset (moved:
% o1+o3, clear: o2). Check whichever CSVs exist locally; assert at least one.
cases={};
for ii=1:numel(allCases)
    if ~isempty(dir(fullfile(out,allCases{ii})))
        cases{end+1}=allCases{ii}; %#ok<AGROW>
    end
end
assert(~isempty(cases),'no obstruction CSV found in %s',out);
fprintf('verifying %d local case(s): %s\n',numel(cases),strjoin(cases,', '));
fprintf('%-20s %8s %8s %10s %10s %10s %9s %9s %10s\n', ...
 'case','t_in','t_out','v_in(kmh)','v_out(kmh)','maxZone','peakDec','maxJerk','firstRx');
for i=1:numel(cases)
    f=fullfile(out,cases{i});
    D=readtable(f);
    t=D.time; x=D.x; v=D.v; a=D.a_new;
    [te,ve]=cross(t,x,v,0);
    [tx,vx]=cross(t,x,v,110);
    inz=x>=0 & x<110;
    if any(inz), vmaxz=max(v(inz)); else, vmaxz=NaN; end
    pdec=min(a);
    j=max(abs(diff(a)))/0.01;
    fr=D.beacon_first_rx(end);
    fprintf('%-20s %8.2f %8.2f %10.2f %10.2f %10.2f %9.2f %9.2f %10.3f\n', ...
        cases{i}(7:end-4),te,tx,ve*3.6,vx*3.6,vmaxz*3.6,-pdec,j,fr);
end
fprintf('\noverspeed (v>30km/h while 0<=x<110) duration:\n');
for i=1:numel(cases)
    D=readtable(fullfile(out,cases{i}));
    os=D.time(D.v>vInLim & D.x>=0 & D.x<110);
    if isempty(os), fprintf('%-20s none\n',cases{i}(7:end-4));
    else, fprintf('%-20s %.2f s (first at t=%.2f)\n',cases{i}(7:end-4),numel(os)*0.01,os(1)); end
end
% beacon-chain evidence: map_ok must follow the channel, not the scene flag
fprintf('\nmap_ok onset (first t with map_ok>0) vs beacon firstRx:\n');
for i=1:numel(cases)
    D=readtable(fullfile(out,cases{i}));
    k=find(D.map_ok>0.5,1);
    if isempty(k), mo=NaN; else, mo=D.time(k); end
    fprintf('%-20s map_ok@t=%.2f  firstRx=%.3f  blockedFrac=%.3f\n', ...
        cases{i}(7:end-4),mo,D.beacon_first_rx(end),mean(D.beacon_blocked));
end
disp('VERIFY_OBSTR_DONE');
end
function [tc,vc]=cross(t,x,v,x0)
k=find(x>=x0,1);
if isempty(k), tc=NaN; vc=NaN; return; end
if k==1, tc=t(1); vc=v(1); return; end
f=(x0-x(k-1))/(x(k)-x(k-1));
tc=t(k-1)+f*(t(k)-t(k-1));
vc=v(k-1)+f*(v(k)-v(k-1));
end
