function verify_school_results()
% Quantitative acceptance for the six school-scenario cases.
% Limits: entry speed at x=0 <= 30 km/h + tol; exit speed at x=110
% <= 60 km/h + tol; inside-zone overspeed reported, not hidden.
out='results_school_scenario';
cases={'school_s0_base.csv','school_s1_oldlogic.csv','school_s2_fast.csv', ...
       'school_s3_bias.csv','school_s4_maplate4p5.csv','school_s5_maplate6p5.csv'};
vInLim=30/3.6; vOutLim=60/3.6; tol=0.05; % 0.05 m/s tolerance (~0.18 km/h)
fprintf('%-18s %8s %8s %10s %10s %10s %9s %9s %8s\n', ...
 'case','t_in','t_out','v_in(kmh)','v_out(kmh)','maxZone','peakDec','maxJerk','t_travel');
for i=1:numel(cases)
    f=fullfile(out,cases{i});
    assert(exist(f,'file')==2,'missing %s',f);
    D=readtable(f);
    t=D.time; x=D.x; v=D.v; a=D.a_new;
    [te,ve]=cross(t,x,v,0);
    [tx,vx]=cross(t,x,v,110);
    inz=x>=0 & x<110;
    if any(inz), vmaxz=max(v(inz)); else, vmaxz=NaN; end
    pdec=min(a);
    j=max(abs(diff(a)))/0.01;
    tt=tx-te;
    okIn = ve<=vInLim+tol;
    okOut= vx<=vOutLim+tol;
    fprintf('%-18s %8.2f %8.2f %10.2f %10.2f %10.2f %9.2f %9.2f %8.2f  in:%d out:%d\n', ...
        cases{i}(8:end-4),te,tx,ve*3.6,vx*3.6,vmaxz*3.6,-pdec,j,tt,okIn,okOut);
end
% inside-zone overspeed duration for each case
fprintf('\noverspeed (v>30km/h while 0<=x<110) duration:\n');
for i=1:numel(cases)
    D=readtable(fullfile(out,cases{i}));
    os=D.time(D.v>vInLim & D.x>=0 & D.x<110);
    if isempty(os), fprintf('%-18s none\n',cases{i}(8:end-4));
    else, fprintf('%-18s %.2f s (first at t=%.2f)\n',cases{i}(8:end-4),numel(os)*0.01,os(1)); end
end
disp('VERIFY_SCHOOL_DONE');
end
function [tc,vc]=cross(t,x,v,x0)
k=find(x>=x0,1);
if isempty(k), tc=NaN; vc=NaN; return; end
if k==1, tc=t(1); vc=v(1); return; end
f=(x0-x(k-1))/(x(k)-x(k-1));
tc=t(k-1)+f*(t(k)-t(k-1));
vc=v(k-1)+f*(v(k)-v(k-1));
end
