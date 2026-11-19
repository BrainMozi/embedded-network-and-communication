function run_school_case(caseName,strategy,infoMode,cruiseMps,mapLateT,stopTime)
% Run one school-scenario case and export the raw log to CSV.
if nargin<6, stopTime=40; end
m='Demo_V2XPhysics_RoadWorks_cs'; load_system(m);
a=[m '/Audi_A8_1'];
set_param([a '/SchoolStrategy'],'Value',num2str(strategy));
set_param([a '/SchoolInfoMode'],'Value',num2str(infoMode));
set_param([a '/SchoolCruiseMps'],'Value',num2str(cruiseMps));
set_param([a '/SchoolMapLateT'],'Value',num2str(mapLateT));
% no fault car in school runs: park the phantom lead far outside radio
% range so the self-built DENM channel stays silent and warning=0
set_param([a '/FaultCar_X'],'Value','2000');
s=sim(m,'StopTime',num2str(stopTime));
assert(isempty(s.ErrorMessage),'PreScan-Simulink failed: %s',s.ErrorMessage);
t =s.get('prescanEgoX').time(:);
x =s.get('prescanEgoX').signals.values(:);
v =s.get('prescanEgoSpeed').signals.values(:);
an=s.get('schoolAccel').signals.values(:);
md=s.get('schoolMode').signals.values(:);
vl=s.get('schoolLimit').signals.values(:);
vt=s.get('schoolTarget').signals.values(:);
xb=s.get('schoolXb').signals.values(:);
mk=s.get('schoolMapOK').signals.values(:);
ao=s.get('campusAccel').signals.values(:);
ph=s.get('campusPhase').signals.values(:);
n=min([numel(t),numel(x),numel(v),numel(an),numel(md),numel(vl),numel(vt),numel(xb),numel(mk),numel(ao),numel(ph)]);
T=table(t(1:n),x(1:n),v(1:n),an(1:n),md(1:n),vl(1:n),vt(1:n),xb(1:n),mk(1:n),ao(1:n),ph(1:n), ...
 'VariableNames',{'time','x','v','a_new','mode','v_limit','v_target','x_believed','map_ok','a_old','phase_old'});
out='results_school_scenario';
if ~exist(out,'dir'), mkdir(out); end
writetable(T,fullfile(out,sprintf('school_%s.csv',caseName)));
fprintf('SCHOOL_CASE_DONE %s rows=%d xend=%.2f vend=%.3f\n',caseName,n,x(n),v(n));
end
