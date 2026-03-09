imgList = {};
imread("valid/1.jpg")


for i = 1:20 
    imgList{end+1} = imread(sprintf("valid/%d.jpg",i));
end

montage(imgList)