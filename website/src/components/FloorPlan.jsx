import React from 'react';

const PLAN_VH = Math.round((1000 * 2401) / 2577);

export function FloorPlan({ rooms, selectedRoomId, onPickRoom }) {
  const mapped = rooms.filter((r) => Array.isArray(r.map) && r.map.length >= 3);
  if (!mapped.length) return null;

  return (
    <div className="plan">
      <img
        src="/floor-plan.jpg"
        alt="Second floor plan of the madrasah with the bookable rooms marked"
        loading="lazy"
      />
      <svg viewBox={`0 0 1000 ${PLAN_VH}`}>
        {mapped.map((r) => {
          const pts = r.map.map((p) => [p.x * 1000, p.y * PLAN_VH]);
          const on = selectedRoomId === r.id;
          const xs = pts.map((p) => p[0]);
          const ys = pts.map((p) => p[1]);
          const minX = Math.min(...xs), maxX = Math.max(...xs);
          const minY = Math.min(...ys), maxY = Math.max(...ys);
          const isSaulat = r.id === 'saulat-room' || String(r.name).toLowerCase().includes('saulat');

          const seats = [];
          if (isSaulat) {
            const rowCounts = [3, 4, 4];
            const maxCols = 4;
            const w = maxX - minX, h = maxY - minY;
            const padX = w * 0.07, topPad = h * 0.22, bottomPad = h * 0.06;
            const cellW = (w - padX * 2) / maxCols;
            const cellH = (h - topPad - bottomPad) / rowCounts.length;
            const sq = Math.min(cellW, cellH) * 0.92;
            const rad = sq * 0.34;
            let seatNum = 1;
            for (let rIdx = 0; rIdx < rowCounts.length; rIdx++) {
              const cy = minY + topPad + (rIdx + 0.5) * cellH;
              for (let c = 0; c < rowCounts[rIdx]; c++) {
                const cx = minX + padX + (c + 0.5) * cellW;
                const n = seatNum++;
                seats.push(
                  <g key={n} pointerEvents="none">
                    <rect
                      x={(cx - sq / 2).toFixed(1)}
                      y={(cy - sq / 2).toFixed(1)}
                      width={sq.toFixed(1)}
                      height={sq.toFixed(1)}
                      fill="none"
                      stroke="#8C8C8C"
                      strokeOpacity="0.55"
                      strokeWidth="1.2"
                    />
                    <circle
                      cx={cx.toFixed(1)}
                      cy={cy.toFixed(1)}
                      r={rad.toFixed(1)}
                      fill="#D6DBD8"
                      fillOpacity="0.92"
                      stroke="#556B61"
                      strokeWidth="1.5"
                    />
                    <text
                      x={cx.toFixed(1)}
                      y={(cy + rad * 0.38).toFixed(1)}
                      style={{
                        font: `700 ${Math.max(9, rad * 1.05).toFixed(1)}px var(--body)`,
                        fill: '#1F2D27',
                        stroke: 'none',
                        textAnchor: 'middle',
                      }}
                    >
                      {n}
                    </text>
                  </g>
                );
              }
            }
          }

          return (
            <g key={r.id}>
              <polygon
                points={pts.map((p) => `${p[0].toFixed(1)},${p[1].toFixed(1)}`).join(' ')}
                className={`pr${on ? ' on' : selectedRoomId ? ' dim' : ''}`}
                tabIndex={0}
                role="button"
                aria-label={`${r.name}${r.onlyDept ? `, ${r.onlyDept} only` : ''}`}
                onClick={() => onPickRoom(r.id)}
                onKeyDown={(e) => {
                  if (e.key === 'Enter' || e.key === ' ') {
                    e.preventDefault();
                    onPickRoom(r.id);
                  }
                }}
              />
              {seats}
              <text
                x={((minX + maxX) / 2).toFixed(1)}
                y={(isSaulat ? minY + (maxY - minY) * 0.14 : (minY + maxY) / 2 + 7).toFixed(1)}
                className={on ? 'on' : undefined}
              >
                {r.name}
              </text>
            </g>
          );
        })}
      </svg>
    </div>
  );
}
