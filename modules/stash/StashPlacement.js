.pragma library

// Local output coordinates. Keep the layer-shell surface available to drags from other windows.
function position(edge, module, screenWidth, screenHeight, width, height, inset) {
    const gap = 6
    let x = module.x + (module.width - width) / 2
    let y = module.edgeY ?? (edge === "bottom" ? module.y : module.y + module.height)

    if (edge === "left" || edge === "right") {
        x = edge === "left" ? module.x + module.width + gap : module.x - width - gap
        y = module.y + (module.height - height) / 2
    } else {
        y += edge === "bottom" ? -height - gap : gap
    }

    const clamp = (value, limit, extent) => Math.round(Math.max(inset, Math.min(value, limit - extent - inset)))
    return { x: clamp(x, screenWidth, width), y: clamp(y, screenHeight, height) }
}
