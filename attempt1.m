%% FINAL robust cropper for your labels
root    = "C:\Users\ajust\OneDrive\Desktop\Work\Matlab\miniProject\dataset"; % has images/ and labels/
outRoot = fullfile(root, "coins_cls");
imgSize = [224 224];
if ~exist(outRoot,'dir'), mkdir(outRoot); end

% class id mapping (exactly your classes)
classMap = containers.Map('KeyType','double','ValueType','char');
classMap(1)  = '1baht';
classMap(5)  = '5baht';
classMap(10) = '10baht';

function d = classDir(base, cid, cmap)
    if isKey(cmap, cid), name = cmap(cid); else, name = sprintf("cls_%g", cid); end
    d = fullfile(base, name);
    if ~exist(d,'dir'), mkdir(d); end
end

imgs = dir(fullfile(root,"images","*.jpg"));
lbls = dir(fullfile(root,"labels","*.txt"));
fprintf("Images: %d | Labels: %d\n", numel(imgs), numel(lbls));
assert(~isempty(imgs) && ~isempty(lbls));

% map label basenames
labelMap = containers.Map('KeyType','char','ValueType','char');
for i=1:numel(lbls)
  [~,b,~] = fileparts(lbls(i).name);
  labelMap(char(b)) = fullfile(lbls(i).folder,lbls(i).name);
end

total = 0;
validIDs = [1 5 10];

for i=1:numel(imgs)
  imgPath = fullfile(imgs(i).folder, imgs(i).name);
  [~,base,~] = fileparts(imgPath);
  if ~isKey(labelMap, char(base)), continue; end
  lblPath = labelMap(char(base));

  I = imread(imgPath); [H,W,~] = size(I);
  lines = readlines(lblPath); lines = lines(strlength(lines)>0);

  for L=1:numel(lines)
    nums = sscanf(char(lines(L)),'%f');
    if numel(nums) < 10, continue; end

    % your format (polygons): [imgW x1 y1 x2 y2 x3 y3 x4 y4 cls_or_something]
    % class could be second-to-last OR last
    c9 = round(nums(9));  % candidate class at index 9
    c10 = round(nums(10));% candidate class at index 10

    if ismember(c9, validIDs)
        cls = c9;
        % corners: x = [2 4 6 8], y = [3 5 7 10]  (y4 comes from the last field)
        xs = [nums(2) nums(4) nums(6) nums(8)];
        ys = [nums(3) nums(5) nums(7) nums(10)];
    elseif ismember(c10, validIDs)
        cls = c10;
        % corners: x = [2 4 6 8], y = [3 5 7 9]   (y4 is index 9)
        xs = [nums(2) nums(4) nums(6) nums(8)];
        ys = [nums(3) nums(5) nums(7) nums(9)];
    else
        continue; % unknown pattern
    end

    % clamp & crop
    xmin = max(1, floor(min(xs))); xmax = min(W, ceil(max(xs)));
    ymin = max(1, floor(min(ys))); ymax = min(H, ceil(max(ys)));
    bw = xmax - xmin + 1; bh = ymax - ymin + 1;
    if bw < 5 || bh < 5, continue; end

    crop = imcrop(I,[xmin ymin bw bh]); if isempty(crop), continue; end
    crop = imresize(crop, imgSize);

    outDir = classDir(outRoot, cls, classMap);
    outName = sprintf("%s_cls%g_%03d.jpg", base, cls, L);
    imwrite(crop, fullfile(outDir,outName), 'jpg', 'Quality', 95);
    total = total + 1;
  end
end

fprintf("✅ Done. Saved %d crops into %s\n", total, outRoot);
