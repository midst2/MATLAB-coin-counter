function showCoinPrediction(img, netCoins)
model = netCoins;
% sanity check
    if isempty(model)
        error('Global variable "model" is empty. Load it first using "global model; S=load(''netCoins2.mat''); model=S.netCoins;"');
    end

   if ischar(img) || isstring(img)
        I = imread(img);
    else
        I = img;    % already an image matrix
    end
    if size(I,3)==1, I = repmat(I,1,1,3); end
    Iin = imresize(I, [224 224]);

[scores] = predict(model, Iin);
[bestScore, bestIdx] = max(scores);
classes = string(model.Layers(end).Classes);
label = classes(bestIdx);
disp(scores)
disp(label);

end
