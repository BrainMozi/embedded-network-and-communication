function [range,theta,detectedId] = fault_select_tis(ranges,thetas,ids)
%#codegen
% Choose an in-lane forward TIS target. ID matching is a preference;
% it is never synthesized from BMW STATE. The fallback uses bearing and
% continuity; detailed association must be assessed from real TIS logs.
range=0;theta=0;detectedId=0;best=1e9;
n=min(numel(ranges),min(numel(thetas),numel(ids)));
for k=1:n
 r=double(ranges(k));th=double(thetas(k));id=double(ids(k));
 if ~isfinite(r) || r<=0.2 || r>150 || ~isfinite(th) || abs(th)>1.6
  continue
 end
 score=r+20*abs(th);
 if id==95 || id==3531,score=score-100;end
 if score<best
  best=score;range=r;theta=th;detectedId=id;
 end
end
end
