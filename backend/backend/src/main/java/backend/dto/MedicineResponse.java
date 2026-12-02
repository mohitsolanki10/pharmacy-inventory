package backend.dto;

import backend.entity.ScheduleType;

import java.math.BigDecimal;

public record MedicineResponse(
        Long id,
        String name,
        String genericName,
        String manufacturer,
        Integer categoryId,
        String categoryName,
        String hsnCode,
        BigDecimal gstPercent,
        ScheduleType scheduleType,
        String packSize,
        Integer reorderLevel,
        Boolean active
) {
}
