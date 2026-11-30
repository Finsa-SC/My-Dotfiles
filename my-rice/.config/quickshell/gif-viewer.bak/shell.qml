import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: root
    
    // Load gifs config
    FileView {
        id: gifsFile
        path: Quickshell.cachePath() + "/gifs.json"
        watchChanges: true
        blockLoading: true
        
        onFileChanged: {
            reloadGifs()
        }
    }
    
    ListModel {
        id: gifsModel
    }
    
    function reloadGifs() {
        try {
            const text = gifsFile.text()
            if (!text || text.trim().length === 0) {
                return
            }
            const data = JSON.parse(text)
            gifsModel.clear()
            if (data.gifs && Array.isArray(data.gifs)) {
                data.gifs.forEach(gif => {
                    gifsModel.append(gif)
                })
            }
        } catch(e) {
            console.error("Failed to parse gifs.json:", e)
        }
    }
    
    Component.onCompleted: {
        reloadGifs()
    }
    
    // Floating GIF windows
    Repeater {
        model: gifsModel
        
        FloatingWindow {
            required property var model
            
            width: model.width
            height: model.height
            x: model.x
            y: model.y
            color: "transparent"
            visible: true
            
            Item {
                anchors.fill: parent
                
                AnimatedImage {
                    id: gifImage
                    anchors.fill: parent
                    source: "file://" + model.path
                    playing: true
                    cache: true
                }
                
                MouseArea {
                    id: dragArea
                    anchors.fill: parent
                    
                    property int lastMouseX: 0
                    property int lastMouseY: 0
                    property bool isDragging: false
                    property bool isResizing: false
                    property int resizeEdge: 0
                    
                    onPressed: {
                        isDragging = true
                        lastMouseX = mouseX
                        lastMouseY = mouseY
                        parent.forceActiveFocus()
                        
                        const threshold = 10
                        const nearRight = (mouseX > parent.width - threshold)
                        const nearBottom = (mouseY > parent.height - threshold)
                        
                        if (nearRight && nearBottom) {
                            isResizing = true
                            resizeEdge = 4
                        } else if (nearRight) {
                            isResizing = true
                            resizeEdge = 1
                        } else if (nearBottom) {
                            isResizing = true
                            resizeEdge = 2
                        }
                    }
                    
                    onMouseXChanged: {
                        if (!isDragging) return
                        
                        const deltaX = mouseX - lastMouseX
                        const deltaY = mouseY - lastMouseY
                        
                        if (isResizing) {
                            if (resizeEdge === 1 || resizeEdge === 4) {
                                const newWidth = Math.max(50, parent.width + deltaX)
                                parent.width = newWidth
                            }
                            if (resizeEdge === 2 || resizeEdge === 4) {
                                const newHeight = Math.max(50, parent.height + deltaY)
                                parent.height = newHeight
                            }
                        } else {
                            parent.parent.x += deltaX
                            parent.parent.y += deltaY
                        }
                        
                        lastMouseX = mouseX
                        lastMouseY = mouseY
                    }
                    
                    onReleased: {
                        isDragging = false
                        isResizing = false
                        resizeEdge = 0
                        
                        root.updateGifInConfig(model.id, {
                            x: parent.parent.x,
                            y: parent.parent.y,
                            width: parent.width,
                            height: parent.height
                        })
                    }
                }
            }
            
            Keys.onEscapePressed: {
                root.removeGif(model.id)
            }
        }
    }
    
    function updateGifInConfig(id, updates) {
        try {
            const text = gifsFile.text()
            if (!text || text.trim().length === 0) {
                return
            }
            const data = JSON.parse(text)
            const gifIndex = data.gifs.findIndex(g => g.id === id)
            
            if (gifIndex !== -1) {
                Object.assign(data.gifs[gifIndex], updates)
                gifsFile.text = JSON.stringify(data, null, 2)
            }
        } catch(e) {
            console.error("Failed to update config:", e)
        }
    }
    
    function removeGif(id) {
        try {
            const text = gifsFile.text()
            if (!text || text.trim().length === 0) {
                return
            }
            const data = JSON.parse(text)
            data.gifs = data.gifs.filter(g => g.id !== id)
            gifsFile.text = JSON.stringify(data, null, 2)
        } catch(e) {
            console.error("Failed to remove gif:", e)
        }
    }
}
