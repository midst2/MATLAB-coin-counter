function detectCoinsCircles(imgPath, netCoins)
% detectCoinsCircles  Detect coins via circles and classify each one (required).
% Usage:
%   detectCoinsCircles("multi.jpg", netCoins)
%
% Notes:
% - Classifier (netCoins) is required.
% - Adjust rMin/rMax, Sensitivity, and EdgeThreshold if needed.

    % ---------- Require classifier ----------
    if nargin < 2 || isempty(netCoins)
        error('Classifier (netCoins) is required. Call detectCoinsCircles(imgPath, netCoins)');
    end

    % ---------- Read & preprocess image ----------
    I = imread(imgPath);
    if size(I,3)==1, I = repmat(I,1,1,3); end

    % Light denoise + glare softening
    I2  = imgaussfilt(I, 1.0);
    HSV = rgb2hsv(I2);
    V   = HSV(:,:,3);
    glareMask = V > 0.90;          % tweak 0.88–0.95 if needed
    Vf  = medfilt2(V, [9 9]);
    V(glareMask) = Vf(glareMask);
    HSV(:,:,3) = V;
    Iprep = hsv2rgb(HSV);

    G = rgb2gray(Iprep);
    G = imadjust(G);

    % ---------- Circle detection parameters ----------
    [H, W] = size(G);
    rMin = 60;
    rMax = round(min(H, W) * 0.12);  % about 12% of image height/width
    baseParams = {'Sensitivity',0.92, 'EdgeThreshold',0.05};

    % Detect both bright and dark circles
    [cB, rB, mB] = imfindcircles(G, [rMin rMax], 'ObjectPolarity','bright', baseParams{:})
    [cD, rD, mD] = imfindcircles(G, [rMin rMax], 'ObjectPolarity','dark',   baseParams{:})
    centers = [cB; cD];
    radii   = [rB; rD];
    metric  = [mB; mD];

    % Keep strongest few
    maxKeep = 15;
    if ~isempty(metric)
        [~, ord] = sort(metric, 'descend');
        ord = ord(1:min(maxKeep, numel(ord)));
        centers = centers(ord,:); radii = radii(ord); metric = metric(ord);
    end

    % ---------- Remove overlaps ----------
    if ~isempty(radii)
        keep = true(size(radii));
        for i = 1:numel(radii)
            if ~keep(i), continue; end
            for j = i+1:numel(radii)
                if ~keep(j), continue; end
                dx = centers(i,1) - centers(j,1);
                dy = centers(i,2) - centers(j,2);
                dist = sqrt(dx^2 + dy^2);
                if dist < max(12, 0.5 * min(radii(i), radii(j)))
                    if metric(i) >= metric(j)
                        keep(j) = false;
                    else
                        keep(i) = false;
                        break;
                    end
                end
            end
        end
        centers = centers(keep,:); radii = radii(keep);
    end

    if isempty(radii)
        figure; imshow(I); title('No circles detected — adjust rMin/rMax or sensitivity.');
        return;
    end

    % ---------- Prepare for classification ----------
    inputSize = [224 224];
    classes = [];
    try
        classes = string(netCoins.Layers(end).Classes);
    catch
        L = netCoins.Layers;
        idx = find(arrayfun(@(l) isprop(l,'Classes'), L), 1, 'last');
        if ~isempty(idx), classes = string(L(idx).Classes); end
    end

    % ---------- Classify each detected coin ----------
    figure; imshow(I); hold on;
    viscircles(centers, radii, 'LineWidth', 3);

    coins = {};
    for k = 1:numel(radii)
        r = radii(k); c = centers(k,:);
        x = round(c(1) - r); y = round(c(2) - r); w = round(2*r); h = w;

        % Clip to bounds
        x = max(1, x); y = max(1, y);
        if x+w-1 > size(I,2), w = size(I,2)-x+1; end
        if y+h-1 > size(I,1), h = size(I,1)-y+1; end
        if w < 10 || h < 10, continue; end

        crop = imcrop(I, [x y w h]);
        if size(crop,3)==1, crop = repmat(crop,1,1,3); end
        crop = imresize(crop, inputSize);

        % Predict using provided classifier
        [scores] = predict(netCoins, crop);
        [bestScore, bestIdx] = max(scores);
        label = classes(bestIdx);

        % Display label on image
        rectangle('Position', [x y w h], 'EdgeColor','y', 'LineWidth',2);
        txt = sprintf("%s (%.0f%%)", label, bestScore*100);
        text(x+w/2, y-6, txt, 'Color','y', 'FontSize',12, 'FontWeight','bold', ...
            'HorizontalAlignment','center', 'VerticalAlignment','bottom');

        coins{end+1} = crop;
    end

    hold off;
    title('Detected & classified coins');

    if ~isempty(coins)
        figure; montage(coins);
        title('Cropped coins (input to classifier)');
    end
end
