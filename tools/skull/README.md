# The bones of the Skull look

`draw.py` draws `modules/visuals/skull/*.png`: the skull and the jaw as shares of bone, lamp light and ground colour (so they take any
wallpaper's colours), and a relief of each that `visuals-skull-bone.vert` turns. You only need it to change the drawings.

The bones are from BodyParts3D, © The Database Center for Life Science, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/),
as packed in the npm package `@dagno/anatomy-model` 0.1.2. The drawings are adapted from them and keep that licence.

```bash
npm pack @dagno/anatomy-model@0.1.2 && tar xzf dagno-anatomy-model-0.1.2.tgz
pip install numpy scipy opencv-python-headless embreex trimesh
python3 tools/skull/draw.py package/model modules/visuals/skull 0.85
```

It prints the size of each drawing and where the middle of the view lies: `SkullLook.qml` and `SkullJaw.qml` hold those numbers.
