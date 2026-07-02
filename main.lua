local params = Style.GetParameterValues()
local baseDiameter = params.Dimensions.BaseDiameter
local baseHeight = params.Dimensions.BaseHeight
local cameraHeight = params.Dimensions.CameraHeight
local diameterSymbol = params.Symbol.DiameterSymbol
local locationSymbol = params.Symbol.Location
local symbolVerticalOffset = params.Symbol.SymbolVerticalOffset
local symbolHorizontalOffset = params.Symbol.SymbolHorizontalOffset
local cameraRotationAngle = params.CameraRotation.CameraRotationAngle
local connectionParam = params.Connection
local portOffset = params.Connection.PortOffset
local distanceBetweenPorts = params.Connection.DistanceBetweenPorts
local locationPorts = tonumber(params.Connection.LocationPorts)

local baseAngle = 4
local camAxis = Axis3D(Point3D(0,0,baseHeight+baseDiameter*0.475),Vector3D(1,0,0))
local camCenter = camAxis:GetOrigin():GetZ()

function base()
    local extrParam = ExtrusionParameters(baseHeight)
    extrParam.ForwardDirectionDraftAngle = math.rad(baseAngle)
    return Extrude(CreateCircle2D(Point2D(0,0),baseDiameter/2),extrParam)
end

function cupola()
    local rCupola = baseDiameter/2-math.tan(math.rad(4))*baseHeight-1
    local hCupola = baseDiameter*0.8
    local cupolaCurve = CreateEllipticalArc2DByCenterStartEndPoints(Point2D(0,0),0,rCupola,hCupola,Point2D(rCupola,0),Point2D(0,hCupola),false)
    local initialCurvePlacement = Placement3D(Point3D(0, 0, baseHeight), Vector3D(0, -1, 0), Vector3D(1, 0, 0))
    local parameters =  RevolutionParameters(math.pi*2)
    parameters.InwardOffset = 10
    local cupola = Revolve(cupolaCurve, initialCurvePlacement, CreateZAxis3D(), parameters)
    local cutoutPlac = Placement3D(Point3D(0,-baseDiameter/2,camCenter),Vector3D(0,1,0),Vector3D(1,0,0))
    local cutout = CreateRightCircularCylinder(baseDiameter*0.375,baseDiameter,cutoutPlac)
    return Subtract(cupola,cutout)
end

function camera()
    local xCam = 0.375*baseDiameter
    local yCam = 0.375*baseDiameter
    local hCutCam = camCenter+math.cos(math.pi/3)*yCam
    local camraContour = CreateEllipticalArc2DByCenterStartEndPoints(Point2D(0,0),0,xCam,yCam,Point2D(xCam,0),Point2D(-xCam,0),false)
    local contourPlacement = Placement3D(Point3D(0,0,camCenter),Vector3D(0,0,1),Vector3D(1,0,0))
    local parameters = RevolutionParameters(math.pi*2)
    local rotAxis = Axis3D(Point3D(0,0,camCenter),Vector3D(1,0,0))
    local bodyCam = Revolve(camraContour,contourPlacement,rotAxis,parameters)
    bodyCam = Subtract(bodyCam,CreateRightCircularCylinder(xCam,yCam/2):Shift(0,0,hCutCam))
    local rLensHolder = math.sin(math.pi/3)*yCam*0.9
    local lensHolder = CreateRightCircularCylinder(rLensHolder,2):Shift(0,0,hCutCam)
    local lensHolderCut = Subtract(CreateBlock(rLensHolder*2,rLensHolder*2,2),CreateBlock(rLensHolder,rLensHolder*2,5))
    lensHolder = Subtract(lensHolder,lensHolderCut:Shift(0,0,hCutCam))
    local lens = Unite(
        CreateRightCircularCylinder(rLensHolder/4,2):Shift(0,rLensHolder/2,hCutCam),
        CreateRightCircularCylinder(rLensHolder/4,2):Shift(0,-rLensHolder/2,hCutCam)
        )
    lensHolder = Subtract(lensHolder,lens)
    local cam = Unite(bodyCam,lensHolder)

    return cam:Rotate(camAxis,-math.rad(cameraRotationAngle))
end

local camera = Unite({base(),cupola(),camera()})
Style.SetDetailedGeometry(ModelGeometry():AddSolid(camera))

--Port
function portPlac( dir )
    local portX = distanceBetweenPorts/2*dir
    local portY = ((baseDiameter*0.5)^2-portX^2)^0.5-math.tan(math.rad(4))*portOffset
    local portPlac = Placement3D(Point3D(-portX,portY,portOffset),Vector3D(0,1,0),Vector3D(1,0,0))
    return portPlac:Rotate(CreateZAxis3D(),math.pi*0.5*locationPorts)
end

Style.GetPort("Power"):SetPlacement(portPlac(-1))
Style.GetPort("Data"):SetPlacement(portPlac(1))

local symbShiftX = symbolHorizontalOffset
local symbShiftY = -symbolVerticalOffset
local symbShiftZ = -1
local symbShiftVX = -1

if locationSymbol == "1" then
    symbShiftX = symbolVerticalOffset
    symbShiftY = 0
    symbShiftZ = diameterSymbol/2*100+symbolHorizontalOffset
    symbShiftVX = 1
end

function symbol()
    local shiftMatrix = Matrix3D()
    local diameterSymbol = params.Symbol.DiameterSymbol
    local geometrySet  = GeometrySet2D()
    local hCam = diameterSymbol/3
    local lCam  = 2*((diameterSymbol/2)^2-(hCam/2)^2)^0.5
    local lLens = hCam*math.cos(math.pi/6)
    local lensPoint1  = Point2D(0,lCam/2-lLens)
    local lensPoint2  = Point2D(hCam/2,lCam/2)
    local lensPoint3  = Point2D(-hCam/2,lCam/2)
    local lensContour = CreatePolyline2D({lensPoint1,lensPoint2,lensPoint3,lensPoint1})
    geometrySet:AddCurve(lensContour)
    geometrySet:AddLineColorSolidArea(FillArea(lensContour))
    local lBody  = lCam-lLens
    local body  = CreateRectangle2D(Point2D(0,-lLens/2),0,hCam,lBody)
    geometrySet:AddCurve(body)
    geometrySet:AddLineColorSolidArea(FillArea(body))
    local circle = CreateCircle2D(Point2D(0,0),diameterSymbol/2)
    geometrySet:AddCurve(circle)
    return geometrySet
end

local symbolPlacement = Placement3D(Point3D(symbShiftX,symbShiftY,symbShiftZ),Vector3D(0,0,1),Vector3D(symbShiftVX,0,0))
local symbolGeometry = symbol()
local symbol  = ModelGeometry()
symbol:AddGeometrySet2D(symbolGeometry,symbolPlacement)
Style.SetSymbolGeometry(symbol)